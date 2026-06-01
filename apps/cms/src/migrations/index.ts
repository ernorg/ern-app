import * as migration_20260201_163914 from "./20260201_163914";
import * as migration_20260201_180857 from "./20260201_180857";
import * as migration_20260224_add_team_members from "./20260224_add_team_members";
import * as migration_20260224_fix_locale_enums from "./20260224_fix_locale_enums";
import * as migration_20260224_fix_pages_rels from "./20260224_fix_pages_rels";
import * as migration_20260225_drop_custom_status_fields from "./20260225_drop_custom_status_fields";
import * as migration_20260226_add_blog_category_tone from "./20260226_add_blog_category_tone";
import * as migration_20260311_add_pl_tr_locales from "./20260311_add_pl_tr_locales";

export const migrations = [
	{
		up: migration_20260201_163914.up,
		down: migration_20260201_163914.down,
		name: "20260201_163914",
	},
	{
		up: migration_20260201_180857.up,
		down: migration_20260201_180857.down,
		name: "20260201_180857",
	},
	{
		up: migration_20260224_add_team_members.up,
		down: migration_20260224_add_team_members.down,
		name: "20260224_add_team_members",
	},
	{
		up: migration_20260224_fix_locale_enums.up,
		down: migration_20260224_fix_locale_enums.down,
		name: "20260224_fix_locale_enums",
	},
	{
		up: migration_20260224_fix_pages_rels.up,
		down: migration_20260224_fix_pages_rels.down,
		name: "20260224_fix_pages_rels",
	},
	{
		up: migration_20260225_drop_custom_status_fields.up,
		down: migration_20260225_drop_custom_status_fields.down,
		name: "20260225_drop_custom_status_fields",
	},
	{
		up: migration_20260226_add_blog_category_tone.up,
		down: migration_20260226_add_blog_category_tone.down,
		name: "20260226_add_blog_category_tone",
	},
	{
		up: migration_20260311_add_pl_tr_locales.up,
		down: migration_20260311_add_pl_tr_locales.down,
		name: "20260311_add_pl_tr_locales",
	},
];
