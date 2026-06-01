import {
	type MigrateDownArgs,
	type MigrateUpArgs,
	sql,
} from "@payloadcms/db-postgres";

export async function up({ db }: MigrateUpArgs): Promise<void> {
	await db.execute(sql`
    CREATE TYPE "public"."enum_blog_categories_tone" AS ENUM('primary', 'emerald', 'blue', 'graphite', 'violet', 'amber', 'rose');
    ALTER TABLE "blog_categories" ADD COLUMN "tone" "enum_blog_categories_tone" DEFAULT 'primary';
  `);
}

export async function down({ db }: MigrateDownArgs): Promise<void> {
	await db.execute(sql`
    ALTER TABLE "blog_categories" DROP COLUMN IF EXISTS "tone";
    DROP TYPE IF EXISTS "public"."enum_blog_categories_tone";
  `);
}
