/**
 * Format a date string for display in the marketing site.
 *
 * Uses `month: "short"` for compact card/list contexts.
 * For long-form article headers, pass `style: "long"`.
 */
export function formatDate(
	dateString: string,
	locale: string,
	style: "short" | "long" = "short",
): string {
	return new Intl.DateTimeFormat(locale, {
		year: "numeric",
		month: style === "long" ? "long" : "short",
		day: "numeric",
	}).format(new Date(dateString));
}
