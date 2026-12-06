-- Add account privacy and interaction preferences to existing profiles.

ALTER TABLE public.profiles
ADD COLUMN IF NOT EXISTS profile_visibility text NOT NULL DEFAULT 'public'
    CHECK (profile_visibility IN ('public', 'friends_only', 'private')),

ADD COLUMN IF NOT EXISTS friend_request_policy text NOT NULL DEFAULT 'anyone'
    CHECK (friend_request_policy IN ('anyone', 'no_one')),

ADD COLUMN IF NOT EXISTS follow_policy text NOT NULL DEFAULT 'anyone'
    CHECK (follow_policy IN ('anyone', 'no_one'));

COMMENT ON COLUMN public.profiles.profile_visibility IS
    'Controls who can view a user profile.';

COMMENT ON COLUMN public.profiles.friend_request_policy IS
    'Controls who can send a user friend requests.';

COMMENT ON COLUMN public.profiles.follow_policy IS
    'Controls who can follow a user profile.';
