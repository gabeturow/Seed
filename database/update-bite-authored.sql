-- Marks work written by BITE itself and puts it first in library search.
-- Safe to run more than once.
alter table public.articles add column if not exists bite_authored boolean not null default false;
create index if not exists articles_bite_authored_idx on public.articles (bite_authored) where bite_authored;

create or replace function public.search_articles(q text default null, topic bigint default null, source bigint default null, only_status text default 'approved')
 returns setof articles language sql stable set search_path to 'public' as $function$
  select a.*
  from public.articles a
  where a.status = only_status
    and (source is null or a.source_id = source)
    and (topic is null or exists (
          select 1 from public.article_topics t
          where t.article_id = a.id and t.topic_id = topic))
    and (
      q is null or btrim(q) = ''
      or a.search @@ websearch_to_tsquery('english', q)
      or a.title ilike '%' || btrim(q) || '%'
      or a.authors ilike '%' || btrim(q) || '%'
      or a.summary ilike '%' || btrim(q) || '%'
      or exists (select 1 from public.article_topics at2
                 join public.topics tp on tp.id = at2.topic_id
                 where at2.article_id = a.id
                   and (regexp_replace(lower(tp.name), '[ -]', '', 'g') like '%' || regexp_replace(lower(btrim(q)), '[ -]', '', 'g') || '%'
                        or exists (select 1 from public.topic_synonyms sy
                                   where sy.topic_id = tp.id
                                     and regexp_replace(sy.synonym, '[ -]', '', 'g') like '%' || regexp_replace(lower(btrim(q)), '[ -]', '', 'g') || '%')))
      or exists (select 1 from public.sources s
                 where s.id = a.source_id and s.name ilike '%' || btrim(q) || '%')
    )
  order by
    a.bite_authored desc,
    case when q is null or btrim(q) = '' then 0
         else ts_rank(a.search, websearch_to_tsquery('english', q)) end desc,
    coalesce(a.publication_year, extract(year from a.publication_date)::int) desc nulls last,
    a.title asc;
$function$;

-- Existing library entries that are BITE's own work.
update public.articles set bite_authored = true where id in (23, 24, 25, 61, 62, 72, 81, 84, 236, 235);
