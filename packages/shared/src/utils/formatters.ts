/**
 * Number formatters for consistent formatting across apps
 */

export const formatter = new Intl.NumberFormat("en-US", {
	notation: "compact",
	maximumFractionDigits: 1,
});

export const commaFormatter = new Intl.NumberFormat("en-US", {
	notation: "standard",
});

export const longDecimalsFormatter = new Intl.NumberFormat("en-US", {
	notation: "standard",
	maximumSignificantDigits: 8,
});

export const commaFormatterDecimals = new Intl.NumberFormat("en-US", {
	notation: "standard",
	maximumSignificantDigits: 2,
});

export const commaFormatterNoDecimals = new Intl.NumberFormat("en-US", {
	notation: "standard",
	maximumFractionDigits: 0,
});

export const moneyFormatter = new Intl.NumberFormat("en-US", {
	notation: "compact",
	currency: "USD",
	style: "currency",
	maximumSignificantDigits: 3,
});

export const percentFormatter = new Intl.NumberFormat("en-US", {
	notation: "compact",
	style: "percent",
	maximumFractionDigits: 1,
});

export const percentFormatterCommas = new Intl.NumberFormat("en-US", {
	style: "percent",
	minimumFractionDigits: 0,
	maximumFractionDigits: 0,
});

export const currencyFormatter = new Intl.NumberFormat("en-US", {
	style: "currency",
	currency: "USD",
	maximumFractionDigits: 0,
});

export const compactNumberFormatter = new Intl.NumberFormat("en-US", {
	notation: "compact",
	style: "decimal",
	maximumFractionDigits: 1,
});

/**
 * Format number with commas
 */
export function formatWithCommas(value: number): string {
	return new Intl.NumberFormat("en-US").format(value);
}

/**
 * Parse string with commas to number
 */
export function parseWithCommas(value: string): number {
	return Number.parseFloat(value.replace(/,/g, "")) || 0;
}
