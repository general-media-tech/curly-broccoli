-- ═══════════════════════════════════════════════════════════════════════════
-- 1️⃣1️⃣ جدولا العروض وصندوق الفرع  ·  جدولان مفقودان يستدعيهما الكود
-- أُنشئ 2026-08-03 (جلسة عنقود نقطة البيع)
-- ─────────────────────────────────────────────────────────────────────────
-- المشكلة: «أدمن نقاط البيع» + «نقطة البيع» + بوت GMTOffersTool يستدعون
--   gmt_offers و branch_transfers، وهما **غير معرّفين بأي SQL** ⇒ الميزتان
--   (إدارة العروض · صندوق الفرع/التحصيل/المصاريف) معطّلتان على قاعدة نظيفة.
--   الكود نفسه يعترف: «تأكد من وجود جدول gmt_offers في Supabase».
-- المخطّط أدناه **مطابق تماماً لما يكتبه/يقرأه الكود** (لا تخمين — درس تحليل التكرار).
-- آمن لإعادة التشغيل (idempotent).
-- ملاحظة: gmt_reservations (العرابين) مُؤجَّل لجلسة «الأوردرات» (مالكه الحقيقي الذي يكتبه).
-- ═══════════════════════════════════════════════════════════════════════════

-- ── جدول العروض ──────────────────────────────────────────────
create table if not exists gmt_offers (
  id             uuid primary key default gen_random_uuid(),
  name           text not null,
  description    text,
  image_url      text,
  reel_url       text,
  offer_price    numeric default 0,
  offer_type     text default 'single',   -- single | bundle | announce
  products       text,                     -- JSON.stringify لمعرّفات منتجات الباقة
  product_id     text,                     -- منتج الجرد المرتبط (العرض الفردي)
  original_price numeric,
  ends_at        timestamptz,
  is_active      boolean default true,
  store_offer_id text,                     -- معرّف العرض بقاعدة المتجر (مزامنة GMTOffersTool)
  site_news_id   text,                     -- معرّف الخبر بالموقع (مزامنة)
  created_at     timestamptz default now()
);
create index if not exists idx_gmt_offers_active on gmt_offers(is_active);
create index if not exists idx_gmt_offers_type   on gmt_offers(offer_type);

-- ── جدول حركات صندوق الفرع (تحصيل / مصاريف / تحويلات نقدية) ──────
-- ملاحظة: هذا **غير** branch_stock_transfers (ذاك للمخزون؛ هذا للنقد).
create table if not exists branch_transfers (
  id            uuid primary key default gen_random_uuid(),
  branch_key    text not null,
  branch_name   text,
  amount        numeric default 0,   -- موجب = تحصيل/إيداع · سالب = مصروف/خصم
  type          text,                -- expense | (فارغ = تحصيل/تحويل)
  note          text,
  transfer_date date,
  confirmed_by  text,
  created_by    text,
  created_at    timestamptz default now()
);
create index if not exists idx_branch_transfers_branch on branch_transfers(branch_key);
create index if not exists idx_branch_transfers_date   on branch_transfers(transfer_date);

-- ── الصلاحيات (كبقية جداول النظام — النمط الحالي permissive) ──
-- ⚠️ تصليب RLS مهمّة أمنية منفصلة (SEC) تُعالَج بجلسة الأمان، لا هنا.
grant select, insert, update, delete on gmt_offers       to anon, authenticated;
grant select, insert, update, delete on branch_transfers to anon, authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- تحقّق بعد التشغيل:
--   insert into gmt_offers(name, offer_price) values ('اختبار', 10) returning id;  -- ثم احذفه
--   insert into branch_transfers(branch_key, amount) values ('haleb', 50) returning id;
-- ═══════════════════════════════════════════════════════════════════════════
