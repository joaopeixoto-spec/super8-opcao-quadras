-- Execute no Supabase SQL Editor. Recomendado testar em projeto novo.
create type public.user_role as enum ('participant','admin');
create table public.profiles(id uuid primary key references auth.users(id) on delete cascade, full_name text, role public.user_role not null default 'participant', created_at timestamptz default now());
create function public.new_profile() returns trigger language plpgsql security definer set search_path=public as $$ begin insert into public.profiles(id,full_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name','')); return new; end $$;
create trigger auth_user_profile after insert on auth.users for each row execute procedure public.new_profile();
create table public.tournaments(id uuid primary key default gen_random_uuid(),name text not null,event_date date not null,start_time time not null,capacity int not null check(capacity in (16,24)),entry_fee numeric(8,2) not null default 40,pix_key text not null default '34 991668246',status text not null default 'open',created_at timestamptz default now());
create table public.registrations(id uuid primary key default gen_random_uuid(),tournament_id uuid not null references public.tournaments(id) on delete cascade,user_id uuid not null references public.profiles(id) on delete cascade,status text not null default 'pending' check(status in('pending','confirmed','waitlist')),payment_status text not null default 'pending' check(payment_status in('pending','paid')),created_at timestamptz default now(),unique(tournament_id,user_id));
create table public.matches(id uuid primary key default gen_random_uuid(),tournament_id uuid not null references public.tournaments(id) on delete cascade,round text not null,match_no int not null,team_a text not null,team_b text not null,score_a int not null check(score_a>=0),score_b int not null check(score_b>=0),winner text not null,created_by uuid not null references auth.users(id),created_at timestamptz default now());
create function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.profiles where id=auth.uid() and role='admin') $$;
alter table profiles enable row level security;alter table tournaments enable row level security;alter table registrations enable row level security;alter table matches enable row level security;
create policy "profiles read authenticated" on profiles for select to authenticated using(true);
create policy "profile self update limited" on profiles for update to authenticated using(id=auth.uid() and role='participant') with check(id=auth.uid() and role='participant');
create policy "admin manage profiles" on profiles for all to authenticated using(is_admin()) with check(is_admin());
create policy "events public read" on tournaments for select to authenticated using(true);
create policy "admins create events" on tournaments for insert to authenticated with check(is_admin());
create policy "admins update events" on tournaments for update to authenticated using(is_admin()) with check(is_admin());
create policy "registration own or admin read" on registrations for select to authenticated using(user_id=auth.uid() or is_admin());
create policy "participants create own registration" on registrations for insert to authenticated with check(user_id=auth.uid() and payment_status='pending' and status in('pending','waitlist'));
create policy "admin payment manage" on registrations for update to authenticated using(is_admin()) with check(is_admin());
create policy "admin remove registration" on registrations for delete to authenticated using(is_admin());
create policy "scores authenticated read" on matches for select to authenticated using(true);
create policy "only admins publish scores" on matches for insert to authenticated with check(is_admin() and created_by=auth.uid());
create policy "only admins edit scores" on matches for update to authenticated using(is_admin()) with check(is_admin());
create policy "only admins delete scores" on matches for delete to authenticated using(is_admin());
-- Registro/espera em transação: impede exceder vagas. Status waitlist se lotado.
create or replace function public.register_for_tournament(p_tournament_id uuid) returns text language plpgsql security definer set search_path=public as $$
declare t public.tournaments; n int; already int; begin
 if auth.uid() is null then raise exception 'Faça login para se inscrever'; end if;
 select * into t from public.tournaments where id=p_tournament_id and status='open' for update;
 if not found then raise exception 'Evento não encontrado/fechado'; end if;
 select count(*) into already from public.registrations where tournament_id=p_tournament_id and user_id=auth.uid();
 if already>0 then raise exception 'Você já está inscrito'; end if;
 select count(*) into n from public.registrations where tournament_id=p_tournament_id and status in('pending','confirmed');
 if n<t.capacity then insert into public.registrations(tournament_id,user_id,status) values(p_tournament_id,auth.uid(),'pending'); return 'pending'; else insert into public.registrations(tournament_id,user_id,status) values(p_tournament_id,auth.uid(),'waitlist'); return 'waitlist'; end if;
end $$;
grant execute on function public.register_for_tournament(uuid) to authenticated;
-- Após confirmar Pix: admin define payment_status=paid e status=confirmed no painel.
-- Para liberar vaga não paga, admin remove inscrição; promoção da fila requer operação administrativa (ver README).
