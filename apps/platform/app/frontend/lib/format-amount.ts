/**
 * Format a raw numeric string for display with thousands separators.
 * Used by amount inputs that store raw values but display formatted.
 *
 * "5000" → "5,000"
 * "5000.50" → "5,000.50"
 * "" → ""
 */
export function formatDisplayAmount(input: string): string {
	if (!input) return "";
	if (input.includes(".")) {
		const [int, dec] = input.split(".");
		const wholeFormatted =
			int === "" ? "0" : Number(int).toLocaleString("en-US");
		return `${wholeFormatted}.${dec}`;
	}
	return Number(input).toLocaleString("en-US");
}

/**
 * Sanitize a text input value to only allow valid decimal numbers.
 * Strips thousand-separator commas (inserted by formatDisplayAmount)
 * and non-numeric chars, preventing multiple decimal points.
 */
export function sanitizeDecimalInput(value: string): string {
	const raw = value.replace(/[^\d.]/g, "");
	const parts = raw.split(".");
	return parts.length > 2 ? `${parts[0]}.${parts.slice(1).join("")}` : raw;
}
