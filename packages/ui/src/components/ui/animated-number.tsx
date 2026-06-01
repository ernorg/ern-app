"use client";

import { useAnimatedNumber } from "@ui/hooks/use-animated-number";
import { cn } from "@ui/lib/utils";

interface AnimatedNumberProps {
	/** Target number to animate to */
	value: number;
	/** Number of decimal places to show */
	decimals?: number;
	/** Animation duration in ms */
	duration?: number;
	/** Prefix to show before number (e.g., "$") */
	prefix?: string;
	/** Suffix to show after number (e.g., "%") */
	suffix?: string;
	/** CSS class for the wrapper span */
	className?: string;
}

function AnimatedNumber({
	value,
	decimals = 2,
	duration = 500,
	prefix = "",
	suffix = "",
	className,
}: AnimatedNumberProps) {
	const animated = useAnimatedNumber(value, duration);

	const formatted = animated.toLocaleString("en-US", {
		minimumFractionDigits: decimals,
		maximumFractionDigits: decimals,
	});

	return (
		<span className={cn("tabular-nums", className)}>
			{prefix}
			{formatted}
			{suffix}
		</span>
	);
}

export { AnimatedNumber, type AnimatedNumberProps };
