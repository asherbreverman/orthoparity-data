-- 22_sitemap.sql
-- The list of public product and company pages for https://www.orthoparity.com/sitemap.xml.
-- Functions only, no tables. Safe to rerun. Run after 12 (it reads the parent-company rollup that 12 sets).
--
-- products:  every orthopedic FDA record the site has a page for (510(k), De Novo, PMA, HDE), the same set the
--            category directories list (pc_portfolio_510k). The site serves each at /?k=<number>.
-- companies: parent companies only. A subsidiary or acquired company redirects to its parent on the site, so listing
--            it would hand Google a duplicate. A parent is listed when it, or any company that rolls up to it, has
--            at least one record. The site serves each at /?v=<vendor_id>.
-- lastmod:   the date of the latest release note. Every page is rebuilt from that release, so one date covers all.
--            NOT FOUND cases: blank if pc_release_notes is empty; the website then leaves lastmod out.

create or replace function pc_sitemap_pages()
returns jsonb language sql stable as $$
  with p as (
    select distinct upper(trim(knumber)) as knumber, vendor_id
      from pc_portfolio_510k
     where coalesce(trim(knumber), '') <> ''
  ),
  owners as (
    select distinct coalesce(nullif(v.rolls_up_to, ''), v.vendor_id) as vendor_id
      from p join pc_vendors v on v.vendor_id = p.vendor_id
  ),
  parents as (
    select o.vendor_id
      from owners o join pc_vendors v on v.vendor_id = o.vendor_id
     where coalesce(nullif(v.rolls_up_to, ''), v.vendor_id) = v.vendor_id
  )
  select jsonb_build_object(
    'lastmod',   (select max(released_on)::text from pc_release_notes),
    'products',  coalesce((select jsonb_agg(k order by k) from (select distinct knumber as k from p) d), '[]'::jsonb),
    'companies', coalesce((select jsonb_agg(vendor_id order by vendor_id) from parents), '[]'::jsonb)
  )
$$;

grant execute on function pc_sitemap_pages() to anon, authenticated;

-- Quick check after running (expect roughly 18,355 products and about 1,896 companies):
-- select jsonb_array_length(pc_sitemap_pages()->'products')  as products,
--        jsonb_array_length(pc_sitemap_pages()->'companies') as companies,
--        pc_sitemap_pages()->>'lastmod'                        as lastmod;
