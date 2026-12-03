-- Account deletion (Google Play: users can delete their account in the app).
--
-- The signed-in user deletes themself; every synced row goes with them
-- (`user_id ... references auth.users on delete cascade`). Cover images
-- cannot be deleted from SQL (Storage API only): the app removes the user's
-- `covers/<uid>/` files first, then calls this function.
create or replace function public.delete_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
