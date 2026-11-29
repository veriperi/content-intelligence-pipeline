# Content Intelligence Pipeline - live demo
# Run from the project folder:  .\demo.ps1
# Press Enter to move to each next step.
# If you get "not digitally signed", run this once in the terminal first:
#   Unblock-File .\demo.ps1

$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

$pending = "SELECT COUNT(*) AS pending_episodes FROM (SELECT DISTINCT ON (podcast_feed_url, lower(trim(raw_parsed_json->>'title'))) id FROM bronze.episodes_raw WHERE fetch_status='ok' AND raw_parsed_json->>'title' IS NOT NULL ORDER BY podcast_feed_url, lower(trim(raw_parsed_json->>'title')), ingested_at, id) c LEFT JOIN bronze.llm_enrichment_raw l ON l.episode_raw_id = c.id WHERE l.id IS NULL;"
$dupes   = "SELECT episode_raw_id, COUNT(*) FROM bronze.llm_enrichment_raw GROUP BY episode_raw_id HAVING COUNT(*) > 1;"

function Step($title) {
    Write-Host ""
    Write-Host "==== $title ====" -ForegroundColor Cyan
    Read-Host "Press Enter to run"
}

function Sql($query) {
    docker compose exec postgres psql -U postgres -d content_pipeline -P pager=off -c $query
}

Step "1. INGEST: fetch 1 career podcast + its episodes (Bronze)"
Invoke-RestMethod -Uri "http://127.0.0.1:8000/ingest/full" -Method Post -ContentType "application/json" -Body '{"search_terms": ["career"], "podcasts_per_term": 2}' -TimeoutSec 600

Step "2. How many episodes are waiting for AI enrichment?"
Sql $pending

Step "3. ENRICH: send 3 episodes to the LLM (throttled, ~20 sec)"
Invoke-RestMethod -Uri "http://127.0.0.1:8000/enrich/pending?batch_size=3" -Method Post -TimeoutSec 600

Step "4. Pending count again (should be 3 fewer)"
Sql $pending

Step "5. Duplicate check (should be 0 rows)"
Sql $dupes

Step "6. DBT: build Silver + Gold tables and run tests"
Push-Location dbt
dbt run --profiles-dir .
dbt test --profiles-dir .
Pop-Location

Write-Host ""
Write-Host "==== Done. Refresh the dashboard: http://localhost:8501 ====" -ForegroundColor Green

