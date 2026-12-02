begin;

-- expires_at = 0 is the contract and database sentinel for an open-ended
-- funded listing. Existing positive deadlines keep their original behavior.
create or replace function public.campuscrew_funded_application_gate()
returns trigger language plpgsql set search_path='' as $$
declare task public.campuscrew_stellar_tasks; publication public.campuscrew_task_publications;
begin
 select * into task from public.campuscrew_stellar_tasks where id=new.request_id for update;
 select * into publication from public.campuscrew_task_publications where request_id=new.request_id;
 if task.removed_at is not null or not found or publication.status<>'active'
   or (publication.expires_at<>0 and publication.expires_at<=extract(epoch from now()))
   or public.campuscrew_publication_pending_cancel(new.request_id) then
   raise exception 'This task is not accepting applications';
 end if;
 if new.amount>publication.budget then raise exception 'Your quote cannot exceed the funded budget';end if;
 if exists(select 1 from public.campuscrew_stellar_bookings where request_id=new.request_id) then raise exception 'A provider has already been selected';end if;
 return new;
end; $$;

create or replace function public.campuscrew_funded_selection_gate()
returns trigger language plpgsql set search_path='' as $$
declare publication public.campuscrew_task_publications; application public.campuscrew_stellar_applications;
begin
 perform 1 from public.campuscrew_stellar_tasks where id=new.request_id and removed_at is null for update;
 if not found then raise exception 'Task unavailable';end if;
 select * into publication from public.campuscrew_task_publications where request_id=new.request_id;
 if not found or publication.status<>'active'
   or (publication.expires_at<>0 and publication.expires_at<=extract(epoch from now()))
   or public.campuscrew_publication_pending_cancel(new.request_id) then
   raise exception 'The task must have an active funded budget before selection';
 end if;
 select * into application from public.campuscrew_stellar_applications where id=new.application_id and request_id=new.request_id;
 if not found or application.withdrawn_at is not null then raise exception 'This application was withdrawn';end if;
 if new.amount<>application.amount or new.amount>publication.budget then raise exception 'The selected quote exceeds or differs from the funded agreement';end if;
 return new;
end; $$;

create or replace function public.campuscrew_application_edit_guard()
returns trigger language plpgsql set search_path='' as $$
declare task public.campuscrew_stellar_tasks;
begin
  if new.id is distinct from old.id or new.request_id is distinct from old.request_id
    or new.provider_wallet is distinct from old.provider_wallet or new.created_at is distinct from old.created_at then raise exception 'Application identity cannot change';end if;
  select * into task from public.campuscrew_stellar_tasks where id=old.request_id for update;
  if exists(select 1 from public.campuscrew_stellar_bookings where request_id=old.request_id) then raise exception 'Applications are locked because a provider has been selected';end if;
  if new.withdrawn_at is not null then
    if new.amount is distinct from old.amount or new.note is distinct from old.note or new.availability is distinct from old.availability then raise exception 'Withdraw without changing the application';end if;
    new.revision:=old.revision+1;new.task_revision:=old.task_revision;new.updated_at:=now();return new;
  end if;
  if task.removed_at is not null or public.campuscrew_publication_pending_cancel(task.id)
    or not exists(select 1 from public.campuscrew_task_publications p where p.request_id=task.id and p.status='active'
      and (p.expires_at=0 or p.expires_at>extract(epoch from now())) and p.budget>=new.amount) then
    raise exception 'The task is closed or the quote exceeds its funded budget';end if;
  if not exists(select 1 from public.campuscrew_stellar_profiles where wallet=new.provider_wallet and task.category=any(skills) and task.area=any(coverage)) then raise exception 'Add this service and coverage area to your profile before applying';end if;
  new.note:=trim(new.note);new.availability:=trim(new.availability);
  if char_length(new.note)=0 or char_length(new.availability)=0 then raise exception 'Add your availability and application note';end if;
  new.revision:=old.revision+1;new.task_revision:=task.revision;new.updated_at:=now();return new;
end; $$;

create or replace function public.campuscrew_stellar_prepare_escrow(p_wallet text,p_request_id uuid,p_chain_id text,p_contract text,p_token text,p_resolver text)
returns jsonb language plpgsql set search_path='' as $$
declare terms public.campuscrew_stellar_escrows; publication public.campuscrew_task_publications; booking public.campuscrew_stellar_bookings; provider_wallet text; accept_deadline bigint;
begin
 select * into publication from public.campuscrew_task_publications where request_id=p_request_id;
 if not found then return public.campuscrew_prepare_legacy_escrow(p_wallet,p_request_id,p_chain_id,p_contract,p_token,p_resolver);end if;
 select * into booking from public.campuscrew_stellar_bookings where request_id=p_request_id for update;
 if not found or publication.organizer is distinct from p_wallet then raise exception 'Only the task owner can assign this escrow';end if;
 if public.campuscrew_publication_pending_cancel(p_request_id) then raise exception 'A refund is awaiting confirmation';end if;
 if publication.contract_id<>p_contract or publication.status<>'active' or booking.amount>publication.budget then raise exception 'Funded publication does not match this booking';end if;
 select * into terms from public.campuscrew_stellar_escrows where request_id=p_request_id;
 if found then
   if terms.contract_id<>p_contract or terms.chain_id<>p_chain_id or terms.token_id<>p_token or terms.resolver<>p_resolver then raise exception 'Escrow deployment does not match';end if;
   return to_jsonb(terms);
 end if;
 select a.provider_wallet into provider_wallet from public.campuscrew_stellar_applications a where a.id=booking.application_id;
 accept_deadline:=case when publication.expires_at=0 then extract(epoch from now())::bigint+86400 else publication.expires_at end;
 insert into public.campuscrew_stellar_escrows(request_id,chain_id,contract_id,token_id,resolver,organizer,provider,amount,funding_deadline,work_deadline,prefunded,funding_tx)
 values(p_request_id,p_chain_id,p_contract,p_token,p_resolver,p_wallet,provider_wallet,booking.amount,accept_deadline,extract(epoch from now())::bigint+1209600,true,publication.funding_tx) returning * into terms;
 return to_jsonb(terms);
end; $$;

create or replace function public.campuscrew_stellar_board(p_wallet text)
returns jsonb language sql stable set search_path='' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',t.id,'title',t.title,'category',t.category,'area',t.area,'timing',t.timing,'budget',t.budget,'scope',t.scope,'customer',owner.display_name,
    'lifecycleReady',true,'revision',t.revision,'updatedAt',t.updated_at,'own',coalesce(t.requester_wallet=p_wallet,false),
    'applicationCount',(select count(*) from public.campuscrew_stellar_applications where request_id=t.id and withdrawn_at is null),
    'accepted',case when t.requester_wallet=p_wallet or selected.provider_wallet=p_wallet then b.application_id end,
    'status',case when t.removed_at is not null then 'Removed' when b.request_id is not null then case when publication.request_id is not null then 'Awaiting assignment' else 'Awaiting funding' end
      when publication.request_id is null then 'Funding required'
      when public.campuscrew_publication_pending_cancel(t.id) then 'Closing'
      when publication.expires_at<>0 and publication.expires_at<=extract(epoch from now()) then 'Expired' else 'Open' end,
    'publication',case when publication.request_id is not null then jsonb_build_object('fundingTx',publication.funding_tx,'budget',publication.budget,'expiresAt',publication.expires_at,'cancellationTx',publication.cancellation_tx) end,
    'quotes',coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'provider',profile.display_name,'own',a.provider_wallet=p_wallet,'amount',a.amount,'availability',a.availability,'note',a.note,'withdrawnAt',a.withdrawn_at,'revision',a.revision,'taskRevision',a.task_revision,'updatedAt',a.updated_at,'bio',profile.bio,'skills',profile.skills,'coverage',profile.coverage) order by a.created_at)
      from public.campuscrew_stellar_applications a join public.campuscrew_stellar_profiles profile on profile.wallet=a.provider_wallet where a.request_id=t.id and (t.requester_wallet=p_wallet or a.provider_wallet=p_wallet)),'[]'::jsonb)
  ) order by t.created_at desc),'[]'::jsonb)
  from public.campuscrew_stellar_tasks t join public.campuscrew_stellar_profiles owner on owner.wallet=t.requester_wallet
  left join public.campuscrew_task_publications publication on publication.request_id=t.id
  left join public.campuscrew_stellar_bookings b on b.request_id=t.id left join public.campuscrew_stellar_applications selected on selected.id=b.application_id
  where (b.request_id is null and t.removed_at is null and publication.status='active'
    and (publication.expires_at=0 or publication.expires_at>extract(epoch from now())) and not public.campuscrew_publication_pending_cancel(t.id))
    or t.requester_wallet=p_wallet or exists(select 1 from public.campuscrew_stellar_applications a where a.request_id=t.id and a.provider_wallet=p_wallet);
$$;

notify pgrst,'reload schema';
commit;
