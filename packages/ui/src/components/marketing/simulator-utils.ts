/* Shared formatters and helpers for referral + yield simulators */

export const currencyFormatter = new Intl.NumberFormat("en-US", {
	style: "currency",
	currency: "USD",
	maximumFractionDigits: 0,
});

export const integerFormatter = new Intl.NumberFormat("en-US", {
	maximumFractionDigits: 0,
});

const compactCurrencyUnits = [
	{ value: 1_000_000_000_000, suffix: "T" },
	{ value: 1_000_000_000, suffix: "B" },
	{ value: 1_000_000, suffix: "M" },
	{ value: 1_000, suffix: "K" },
] as const;

function formatCompactCurrency(value: number) {
	const absoluteValue = Math.abs(value);

	if (absoluteValue < 1_000) {
		return currencyFormatter.format(Math.round(value));
	}

	let unitIndex = compactCurrencyUnits.findIndex(
		(unit) => absoluteValue >= unit.value,
	);

	if (unitIndex === -1) {
		return currencyFormatter.format(Math.round(value));
	}

	let unit = compactCurrencyUnits[unitIndex];
	let roundedValue = Math.round((absoluteValue / unit.value) * 10) / 10;

	if (roundedValue >= 1000 && unitIndex > 0) {
		unitIndex -= 1;
		unit = compactCurrencyUnits[unitIndex];
		roundedValue = Math.round((absoluteValue / unit.value) * 10) / 10;
	}

	const formattedValue = Number.isInteger(roundedValue)
		? integerFormatter.format(roundedValue)
		: roundedValue.toFixed(1);

	return `${value < 0 ? "-" : ""}$${formattedValue}${unit.suffix}`;
}

export const compactCurrencyFormatter = {
	format: formatCompactCurrency,
};

export function clamp(value: number, min: number, max: number) {
	return Math.min(Math.max(value, min), max);
}

export function formatInteger(value: number) {
	return integerFormatter.format(Math.round(value));
}

export function parseNumeric(value: string) {
	return Number.parseInt(value.replace(/[^\d]/g, ""), 10);
}
