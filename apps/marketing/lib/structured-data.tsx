import Script from "next/script";
import type {
	BlogPosting,
	BreadcrumbList,
	FAQPage,
	FinancialProduct,
	Graph,
	HowTo,
	Organization,
	Thing,
	WebPage,
	WebSite,
} from "schema-dts";
import { siteConfig } from "@/config/site";

/**
 * Converts relative URL to absolute URL
 */
const toAbsoluteUrl = (path: string): string => {
	return path.startsWith("http") ? path : `${siteConfig.url}${path}`;
};

/**
 * Gets the organization schema
 */
export const getOrganization = (): Organization => ({
	"@type": "Organization",
	"@id": `${siteConfig.url}/#/schema/organization/1`,
	name: siteConfig.name,
	url: siteConfig.url,
	logo: `${siteConfig.url}/images/ern-logo.svg`,
	sameAs: ["https://twitter.com/ern_app", "https://github.com/ern-app"],
});

/**
 * Gets the website schema
 */
export const getWebSite = (): WebSite => ({
	"@type": "WebSite",
	"@id": `${siteConfig.url}/#/schema/website/1`,
	name: siteConfig.name,
	url: siteConfig.url,
	publisher: { "@id": `${siteConfig.url}/#/schema/organization/1` },
});

/**
 * Generates breadcrumb list schema
 */
export const generateBreadcrumbs = (
	items: Array<{ title: string; url: string }>,
): BreadcrumbList => {
	const lastUrl = items[items.length - 1]?.url || "";
	const absoluteLastUrl = toAbsoluteUrl(lastUrl);
	return {
		"@type": "BreadcrumbList",
		"@id": `${absoluteLastUrl}#breadcrumb`,
		itemListElement: [{ url: siteConfig.url, title: "Home" }, ...items].map(
			(item, index) => ({
				"@type": "ListItem",
				position: index + 1,
				name: item.title,
				item: toAbsoluteUrl(item.url),
			}),
		),
	};
};

/**
 * Generates WebPage schema
 */
export const generateWebPage = (
	url: string,
	name: string,
	description?: string | null,
	inLanguage = "en-US",
): WebPage => {
	const absoluteUrl = toAbsoluteUrl(url);
	return {
		"@type": "WebPage",
		"@id": absoluteUrl,
		url: absoluteUrl,
		name,
		description: description || undefined,
		isPartOf: { "@id": `${siteConfig.url}/#/schema/website/1` },
		breadcrumb: { "@id": `${absoluteUrl}#breadcrumb` },
		inLanguage,
	};
};

/**
 * Generates FAQ schema
 */
export const generateFAQ = (
	questions: Array<{ question: string; answer: string }>,
): FAQPage => ({
	"@type": "FAQPage",
	mainEntity: questions.map(({ question, answer }) => ({
		"@type": "Question",
		name: question,
		acceptedAnswer: {
			"@type": "Answer",
			text: answer,
		},
	})),
});

/**
 * Generates HowTo schema for the deposit/earn/withdraw flow
 */
export const generateHowTo = (
	name: string,
	description: string,
	steps: Array<{ name: string; text: string }>,
): HowTo => ({
	"@type": "HowTo",
	"@id": `${siteConfig.url}/#howto`,
	name,
	description,
	totalTime: "PT5M",
	step: steps.map((step, index) => ({
		"@type": "HowToStep",
		position: index + 1,
		name: step.name,
		text: step.text,
	})),
	publisher: getOrganization(),
});

/**
 * Generates FinancialProduct schema for the DeFi yield product
 */
export const generateFinancialProduct = (): FinancialProduct => ({
	"@type": "FinancialProduct",
	"@id": `${siteConfig.url}/#product`,
	name: "Ern - Your Stablecoins, Earning Bitcoin",
	description:
		"A non-custodial protocol designed to turn stablecoin yield into long-term Bitcoin accumulation. Stable capital. Bitcoin accumulation. A hedge for the future.",
	provider: getOrganization(),
	category: "DeFi Yield",
	feesAndCommissionsSpecification:
		"10% of yield (no upfront costs, no deposit/withdrawal fees)",
	url: siteConfig.appUrl,
});

/**
 * Generates BlogPosting schema for blog articles
 */
export const generateBlogPostingSchema = (options: {
	title: string;
	description: string;
	slug: string;
	publishedAt: string;
	updatedAt: string;
	author?: string;
	image?: string;
	urlPath?: string;
	inLanguage?: string;
}): BlogPosting => {
	const {
		title,
		description,
		slug,
		publishedAt,
		updatedAt,
		author,
		image,
		urlPath,
		inLanguage = "en-US",
	} = options;
	const url = urlPath
		? toAbsoluteUrl(urlPath)
		: `${siteConfig.url}/news/${slug}`;

	return {
		"@type": "BlogPosting",
		"@id": `${url}#article`,
		headline: title,
		description,
		url,
		datePublished: publishedAt,
		dateModified: updatedAt,
		author: author
			? {
					"@type": "Person",
					name: author,
				}
			: getOrganization(),
		publisher: getOrganization(),
		mainEntityOfPage: {
			"@type": "WebPage",
			"@id": url,
		},
		image: image
			? {
					"@type": "ImageObject",
					url: image,
				}
			: undefined,
		inLanguage,
		isPartOf: { "@id": `${siteConfig.url}/#/schema/website/1` },
	};
};

/**
 * Helper to create a graph of multiple schemas
 */
export const createGraph = (...schemas: Thing[]): Graph => ({
	"@context": "https://schema.org",
	"@graph": schemas,
});

const hashString = (value: string) => {
	let hash = 5381;
	for (const char of value) {
		hash = (hash * 33) ^ char.charCodeAt(0);
	}
	return Math.abs(hash).toString(36);
};

/**
 * Renders JSON-LD outside the regular React tree to avoid client warnings.
 */
export const JsonLd = ({ data, id }: { data: Graph; id?: string }) => {
	const payload = JSON.stringify(data);

	return (
		<Script
			id={id ?? `json-ld-${hashString(payload)}`}
			type="application/ld+json"
			strategy="beforeInteractive"
		>
			{payload}
		</Script>
	);
};
