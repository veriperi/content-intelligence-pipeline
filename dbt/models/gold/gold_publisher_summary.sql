-- Gold: one row per publisher. Averages quality over all scored episodes
-- (not an average of per-podcast averages).
select
    p.publisher,
    count(distinct p.feed_url)          as podcasts,
    count(distinct e.episode_raw_id)    as episodes_analyzed,
    count(en.quality_score)             as episodes_scored,
    round(avg(en.quality_score), 1)     as avg_quality_score
from {{ ref('silver_podcasts') }} p
join {{ ref('silver_episodes') }} e
    on e.podcast_feed_url = p.feed_url
left join {{ ref('silver_episode_enrichment') }} en
    on en.episode_raw_id = e.episode_raw_id
group by 1
