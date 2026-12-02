-- 015: Persist and validate the optional suffix collected during sign-up.
begin;

alter table public.profiles add column if not exists suffix text;

create or replace function public.profile_identity_validate() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.birthdate is not null
     and (new.birthdate > current_date or new.birthdate < date '1900-01-01') then
    raise exception 'INVALID_BIRTHDATE';
  end if;
  if new.last_name is not null and length(btrim(new.last_name)) not between 1 and 60 then
    raise exception 'INVALID_NAME_PART';
  end if;
  if new.first_name is not null and length(btrim(new.first_name)) not between 1 and 60 then
    raise exception 'INVALID_NAME_PART';
  end if;
  if new.middle_name is not null and length(btrim(new.middle_name)) not between 1 and 60 then
    raise exception 'INVALID_NAME_PART';
  end if;
  if new.suffix is not null and length(btrim(new.suffix)) not between 1 and 60 then
    raise exception 'INVALID_NAME_PART';
  end if;
  return new;
end; $$;

drop trigger if exists trg_profile_identity_validate on public.profiles;
create trigger trg_profile_identity_validate
  before insert or update of last_name, first_name, middle_name, suffix, birthdate
  on public.profiles
  for each row execute function public.profile_identity_validate();

create or replace function public.profile_identity_guard() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (new.last_name is distinct from old.last_name
      or new.first_name is distinct from old.first_name
      or new.middle_name is distinct from old.middle_name
      or new.suffix is distinct from old.suffix
      or new.birthdate is distinct from old.birthdate)
     and old.verification_status = 'approved'
     and public.wallet_uid() is not null
     and not public.wallet_is_admin() then
    raise exception 'IDENTITY_FIELDS_PROTECTED';
  end if;
  return new;
end; $$;

drop trigger if exists trg_profile_identity_guard on public.profiles;
create trigger trg_profile_identity_guard
  before update of last_name, first_name, middle_name, suffix, birthdate
  on public.profiles
  for each row execute function public.profile_identity_guard();

revoke all on function public.profile_identity_validate() from public, anon, authenticated;
revoke all on function public.profile_identity_guard() from public, anon, authenticated;

do $$
begin
  if (select count(*) from information_schema.columns
       where table_schema = 'public' and table_name = 'profiles'
         and column_name in ('last_name', 'first_name', 'middle_name', 'suffix', 'birthdate')) <> 5 then
    raise exception 'identity columns missing';
  end if;
  if (select count(*) from pg_trigger
       where tgrelid = 'public.profiles'::regclass
         and tgname in ('trg_profile_identity_validate', 'trg_profile_identity_guard')) <> 2 then
    raise exception 'identity triggers missing';
  end if;
end
$$;

commit;
