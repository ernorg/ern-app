import path from "node:path";
import { fileURLToPath } from "node:url";
import { postgresAdapter } from "@payloadcms/db-postgres";
import { searchPlugin } from "@payloadcms/plugin-search";
import { seoPlugin } from "@payloadcms/plugin-seo";
import { lexicalEditor } from "@payloadcms/richtext-lexical";
import { s3Storage } from "@payloadcms/storage-s3";
import { buildConfig } from "payload";
import { CMS_LOCALE_OPTIONS, DEFAULT_LOCALE } from "shared";
import sharp from "sharp";
import { brand } from "ui/brand";
import {
	BlogCategories,
	BlogPosts,
	LegalDocs,
	Media,
	Pages,
	TeamMembers,
	Users,
} from "./collections";

const filename = fileURLToPath(import.meta.url);
const dirname = path.dirname(filename);

export default buildConfig({
	admin: {
		user: Users.slug,
		importMap: {
			baseDir: path.resolve(dirname),
		},
		components: {
			graphics: {
				Logo: "./components/Logo#Logo",
				Icon: "./components/Icon#Icon",
			},
		},
		meta: {
			titleSuffix: " | Ern CMS",
			icons: [
				{
					rel: "icon",
					type: "image/svg+xml",
					url: brand.faviconPath,
				},
			],
		},
	},
	collections: [
		Users,
		Media,
		Pages,
		BlogPosts,
		BlogCategories,
		LegalDocs,
		TeamMembers,
	],
	editor: lexicalEditor(),
	secret: process.env.PAYLOAD_SECRET || "",
	typescript: {
		outputFile: path.resolve(dirname, "payload-types.ts"),
	},
	db: postgresAdapter({
		pool: {
			connectionString: process.env.DATABASE_URL || "",
		},
		// Resolve migrations independently of runtime working directory.
		migrationDir: path.resolve(dirname, "migrations"),
		// Do not push schema changes in production runtime; rely on explicit migrations.
		push: false,
		// Migrations are committed to repo - run `bunx payload migrate` when schema changes
	}),
	sharp,
	plugins: [
		// SEO Plugin - adds meta fields with visual preview
		seoPlugin({
			collections: ["blog-posts", "pages", "legal-docs"],
			uploadsCollection: "media",
			tabbedUI: true,
			generateTitle: ({ doc }) => (doc?.title ? `${doc.title} | ERN` : "ERN"),
			generateDescription: ({ doc }) => doc?.excerpt || "",
			generateImage: ({ doc }) => doc?.featuredImage,
			generateURL: ({ doc, collectionSlug }) => {
				const baseUrl = process.env.SITE_URL || "https://ern.finance";
				if (collectionSlug === "blog-posts") {
					return `${baseUrl}/news/${doc?.slug}`;
				}
				if (collectionSlug === "pages") {
					return `${baseUrl}/${doc?.slug}`;
				}
				if (collectionSlug === "legal-docs") {
					return `${baseUrl}/${doc?.slug}`;
				}
				return baseUrl;
			},
		}),

		// Search Plugin - fulltext search index
		searchPlugin({
			collections: ["blog-posts", "pages"],
			searchOverrides: {
				fields: ({ defaultFields }) => [
					...defaultFields,
					{ name: "excerpt", type: "text" },
					{ name: "slug", type: "text" },
				],
			},
			beforeSync: ({ originalDoc, searchDoc }) => ({
				...searchDoc,
				title: originalDoc.title,
				excerpt: originalDoc.excerpt || "",
				slug: originalDoc.slug,
			}),
		}),

		// S3 Storage - only enable if S3 credentials are configured
		...(process.env.S3_BUCKET
			? [
					s3Storage({
						collections: {
							media: {
								prefix: "media",
							},
						},
						bucket: process.env.S3_BUCKET,
						config: {
							credentials: {
								accessKeyId: process.env.S3_ACCESS_KEY_ID || "",
								secretAccessKey: process.env.S3_SECRET_ACCESS_KEY || "",
							},
							region: process.env.S3_REGION || "auto",
							endpoint: process.env.S3_ENDPOINT, // For R2/MinIO compatibility
						},
					}),
				]
			: []),
	],
	localization: {
		locales: CMS_LOCALE_OPTIONS,
		defaultLocale: DEFAULT_LOCALE,
		fallback: true,
	},
});
