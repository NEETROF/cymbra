-- What a catalogue sound is, e.g. 'harpsichord' (change: add-music-sound-models): the
-- app draws its picture and names it in its own language. NULL until somebody chooses
-- it in the back office. The known values live in `soundfont_model.rs`.
ALTER TABLE music.soundfonts ADD COLUMN IF NOT EXISTS model TEXT;

-- The sounds already online. A database without them is left as it is.
UPDATE music.soundfonts AS s
SET model = m.model
FROM (VALUES
    ('01a2c8a5-ad0d-76e5-a0be-349b090a9428', 'electric'), -- Bright Electric Piano
    ('01a2c8a5-1a34-752f-924c-4184905ebbcc', 'organ'), -- Church Organ
    ('01a2c8a2-5d36-797b-b8a8-b7361c30b371', 'clavinet'), -- Clavinet
    ('01a2c8a2-ad38-7db0-aba1-cc163a81b1eb', 'drawbar_organ'), -- Drawbar Organ
    ('01a2c8a6-4e87-7c55-af03-78829e94da1e', 'eighties_electric'), -- Electric Piano 80s
    ('01a2c8a6-ade2-7e57-8d96-3a7db70671cf', 'grand'), -- Grand Piano
    ('01a2c8a2-6ca2-70bb-a9b5-1af41caa5d7a', 'harpsichord'), -- Harpsichord
    ('01a2c8a2-987a-7088-8912-f8adadf19697', 'honky_tonk'), -- Honky-Tonk Piano
    ('01a2c8a5-8b33-7c5f-ad4f-876247cb4117', 'percussive_organ'), -- Percussive Organ
    ('01a2c8a5-3ef6-7118-8283-a8576eda93f3', 'rock_organ'), -- Rock Organ
    ('01a2c8a2-7b78-759a-bf24-398babde26c7', 'soft_electric'), -- Soft Electric Piano
    ('upright-piano-kw', 'upright'), -- Upright Piano KW
    ('01a2c8a4-1d8b-73de-b9fc-31bba3cf4ee0', 'brushes'), -- Brush Kit
    ('01a2c8a4-d50d-77ad-9aea-f01b16bc4aa6', 'drum_machine'), -- Drum Machine
    ('01a2c8a4-8887-7904-99ec-b5a588c3dfa8', 'electronic'), -- Electronic Kit
    ('01a2c8a3-f7a6-79f5-9baa-af8fc1b6329c', 'jazz'), -- Jazz Kit
    ('01a2c8a4-4f7b-760c-ab08-37bafa0c9e06', 'power'), -- Power Kit
    ('01a2c8a8-7d53-7c3b-9d80-36c7c09a4e10', 'rock'), -- Recorded Rock Kit
    ('01a2c8a3-d83e-7cc0-a021-98dc542e6b36', 'studio'), -- Studio Kit
    ('01a2c89f-9521-7376-b554-eb9b5e253af5', 'synthesizer')  -- Synthesizer Kit
) AS m (id, model)
WHERE s.id = m.id AND s.model IS NULL;
