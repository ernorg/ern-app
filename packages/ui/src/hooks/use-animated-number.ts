"use client";

import { useEffect, useRef, useState } from "react";

function useAnimatedNumber(target: number, duration = 700, from?: number) {
	const [value, setValue] = useState(from ?? target);
	const previousValue = useRef(from ?? target);

	useEffect(() => {
		if (
			window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ||
			previousValue.current === target
		) {
			setValue(target);
			previousValue.current = target;
			return;
		}

		const start = previousValue.current;
		const startedAt = performance.now();
		let frame = 0;

		const tick = (now: number) => {
			const progress = Math.min(Math.max((now - startedAt) / duration, 0), 1);
			const eased = 1 - (1 - progress) ** 3;
			setValue(start + (target - start) * eased);

			if (progress < 1) {
				frame = window.requestAnimationFrame(tick);
				return;
			}

			previousValue.current = target;
		};

		frame = window.requestAnimationFrame(tick);
		return () => window.cancelAnimationFrame(frame);
	}, [duration, target]);

	return value;
}

export { useAnimatedNumber };
