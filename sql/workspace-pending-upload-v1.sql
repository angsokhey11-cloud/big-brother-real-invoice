begin;
create or replace function public.bb_invoice_workspace_scan_target_v1(p_invoice_id text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v jsonb;
begin
 if auth.uid() is null or not public.bb_is_active_user()
 or not public.bb_has_module_access('invoice_generator','view')
 then raise exception 'Invoice workspace access denied'; end if;
 if not exists(select 1 from private.bb_invoice_workspace_creators_v1 m
 join public.invoices i using(invoice_id)
 where m.creator_user_id=auth.uid() and i.invoice_id=p_invoice_id
 and public.bb_has_location_access(i.location_code))
 then raise exception 'Personal invoice access denied'; end if;
 if not public.bb_real_invoice_can_upload(p_invoice_id) then raise exception 'Upload permission denied'; end if;
 select jsonb_build_object('invoiceId',i.invoice_id,'invoiceNo',i.invoice_no,'invoiceDate',i.invoice_date,
 'customer',i.customer_name_snapshot,'location',i.location_code,'amount',i.grand_total,'outstanding',i.outstanding,'currency',upper(coalesce(i.currency,'USD')))
 into v from public.invoices i
 where i.invoice_id=p_invoice_id and i.outstanding>0
 and lower(trim(coalesce(i.payment_method,''))) in ('credit','partially paid in cash','partially paid in bank')
 and lower(trim(coalesce(i.status,''))) not in ('reversed','cancelled','canceled')
 and not exists(select 1 from public.bb_real_invoice_files f where f.invoice_id=i.invoice_id);
 return jsonb_build_object('success',true,'invoice',v);
end; $$;
revoke all on function public.bb_invoice_workspace_scan_target_v1(text) from public,anon;
grant execute on function public.bb_invoice_workspace_scan_target_v1(text) to authenticated;
commit;
