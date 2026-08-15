-- ═══════════════════════════════════════════════════════════════
-- 9️⃣ جدول stock_moves (حركة المخزون)  — GMT — 2026-08-03
-- ═══════════════════════════════════════════════════════════════
-- السبب: الكود يتحقّق من وجود هذا الجدول (probe في gmt-staff.js) ويأخذ
--        نسخة احتياطية منه، لكنه **غير معرّف بأي ملف SQL** → الفحص يفشل
--        ووظيفة النسخ قد تتعثّر. رسالة الخطأ تُشير لملف
--        GMT_ACCOUNTING_GUARDS.txt وهو **غير موجود** بالحزمة؛ هذا الملف بديله.
--
-- ملاحظة تناسق: لا نُفعّل RLS (تماماً مثل products وباقي جداول الجرد التي
--              تُقرأ وتُكتب بمفتاح anon مباشرة). تفعيل RLS هنا سيكسر التناسق.
-- آمن للتكرار (if not exists) ولا يحذف بيانات.
-- شغّله بـ Supabase → SQL Editor.
-- ═══════════════════════════════════════════════════════════════

create table if not exists stock_moves (
  id           bigserial primary key,
  product_id   bigint,                -- مرجع products.id
  barcode      text,                  -- للربط السريع بالباركود
  branch_key   text,                  -- الفرع (نفس مفتاح الفروع بالنظام)
  move_type    text,                  -- in | out | transfer | adjust | sale | return | count
  qty          numeric default 0,     -- موجب = إدخال، سالب = إخراج
  from_branch  text,                  -- عند التحويل بين الفروع
  to_branch    text,                  -- عند التحويل بين الفروع
  reason       text,                  -- سبب/ملاحظة الحركة
  ref_type     text,                  -- مرجع الحركة: invoice | transfer | count | manual
  ref_id       text,                  -- معرّف المرجع (رقم الفاتورة/التحويل…)
  user_name    text,                  -- من نفّذ الحركة
  detail       jsonb,                 -- تفاصيل إضافية
  created_at   timestamptz default now()
);

create index if not exists ix_stockmoves_product on stock_moves (product_id);
create index if not exists ix_stockmoves_barcode on stock_moves (barcode);
create index if not exists ix_stockmoves_branch  on stock_moves (branch_key);
create index if not exists ix_stockmoves_created on stock_moves (created_at desc);

comment on table stock_moves is 'سجل حركات المخزون: إدخال/إخراج/تحويل/جرد/بيع/إرجاع لكل منتج وفرع';
