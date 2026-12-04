-- Automatically create a Lifebree profile for every new Auth user.

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    INSERT INTO public.profiles (
        id,
        display_name
    )
    VALUES (
        NEW.id,
        COALESCE(
            NULLIF(pg_catalog.btrim(NEW.raw_user_meta_data->>'full_name'), ''),
            NULLIF(pg_catalog.btrim(NEW.raw_user_meta_data->>'name'), ''),
            NULLIF(pg_catalog.split_part(NEW.email, '@', 1), ''),
            'Lifebree member'
        )
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;

-- Create the trigger for new registrations.
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION public.handle_new_user();

-- Backfill profiles for existing Auth users.
INSERT INTO public.profiles (id, display_name)
SELECT
    u.id,
    COALESCE(
        NULLIF(pg_catalog.btrim(u.raw_user_meta_data->>'full_name'), ''),
        NULLIF(pg_catalog.btrim(u.raw_user_meta_data->>'name'), ''),
        NULLIF(pg_catalog.split_part(u.email, '@', 1), ''),
        'Lifebree member'
    )
FROM auth.users u
ON CONFLICT (id) DO NOTHING;
