-- ═══════════════════════════════════════════════════════════════════════════
-- 1️⃣2️⃣ إبطال السجلّات المالية (حذف ناعم بدل الحذف النهائي)
-- أُنشئ 2026-08-03 (عنقود نقطة البيع — صيد نمط ADM-4)
-- ─────────────────────────────────────────────────────────────────────────
-- المبدأ (ADM-4 + معيار محاسبي): السجلّات المالية **لا تُحذف نهائياً**، بل تُبطَل
--   مع أثر (سبب/من/متى) وتبقى للتدقيق. كان تطبيقاً على العمولات (zeroComm) فقط،
--   بينما الديون (gmt_manual_debts) والمصاريف (gmt_expenses) كانت تُحذف حذفاً نهائياً.
-- هذا الملف يضيف أعمدة الإبطال، والكود يُبطِل بدل الحذف ويُخفي المُبطَل من القوائم.
-- آمن لإعادة التشغيل. لا يمسّ بيانات قائمة.
-- ═══════════════════════════════════════════════════════════════════════════

alter table gmt_manual_debts add column if not exists voided      boolean default false;
alter table gmt_manual_debts add column if not exists voided_at   timestamptz;
alter table gmt_manual_debts add column if not exists voided_by   text;
alter table gmt_manual_debts add column if not exists void_reason text;

alter table gmt_expenses     add column if not exists voided      boolean default false;
alter table gmt_expenses     add column if not exists voided_at   timestamptz;
alter table gmt_expenses     add column if not exists voided_by   text;
alter table gmt_expenses     add column if not exists void_reason text;

create index if not exists idx_debts_voided    on gmt_manual_debts(voided);
create index if not exists idx_expenses_voided on gmt_expenses(voided);
