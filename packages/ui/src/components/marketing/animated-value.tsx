"use client";

import { useAnimatedNumber } from "@ui/hooks/use-animated-number";

const integerFormatter = new Intl.NumberFormat("en-US");

interface AnimatedValueProps {
	/** Target number to animate to */
	value: number;
	/** Text before the number (e.g. "$") */
	prefix?: string;
	/** Text after the number (e.g. "%") */
	suffix?: string;
	/** Decimal places to display */
	decimals?: number;
	/** Animation duration in ms */
	duration?: number;
}

function AnimatedValue({
	value,
	prefix = "",
	suffix = "",
	decimals = 0,
	duration = 900,
}: AnimatedValueProps) {
	const animated = useAnimatedNumber(value, duration, 0);

	const formatted =
		decimals > 0
			? animated.toFixed(decimals)
			: integerFormatter.format(Math.round(animated));

	return (
		<>
			{prefix}
			{formatted}
			{suffix}
		</>
	);
}

export { AnimatedValue, type AnimatedValueProps };
