"use client";

import { cn } from "@ui/lib/utils";
import { useEffect, useState } from "react";

/**
 * Construction grid derived from the Ern logo icon geometry.
 *
 * Thin radial lines + quarter-circle arc emanate from the bottom-right corner,
 * extending to all edges of the container — matching the brand guide's
 * architectural construction line treatment (pages 3, 4, 6, 7).
 *
 * The SVG fills 100% of its parent and anchors the origin at the bottom-right
 * corner using preserveAspectRatio="xMaxYMax slice".
 */

const toRad = (deg: number) => (deg * Math.PI) / 180;

// Lines extend far enough to reach any edge regardless of container aspect ratio
const LINE_LENGTH = 3000;

// Ray angles measured from the origin at bottom-right, extending upper-left.
// Derived from the ERN logo starburst ray edge geometry:
//   180° = horizontal left, 270° = vertical up
const LINES = [
	{ angle: 180, opacity: 0.1, delay: 0 },
	{ angle: 207, opacity: 0.12, delay: 120 },
	{ angle: 243, opacity: 0.12, delay: 240 },
	{ angle: 270, opacity: 0.1, delay: 360 },
].map((line) => {
	const rad = toRad(line.angle);
	return {
		...line,
		x2: LINE_LENGTH * Math.cos(rad),
		y2: LINE_LENGTH * Math.sin(rad),
	};
});

// Arc radius — sized to feel proportional within a hero section
const ARC_RADIUS = 500;
const ARC_PATH = `M ${-ARC_RADIUS} 0 A ${ARC_RADIUS} ${ARC_RADIUS} 0 0 1 0 ${-ARC_RADIUS}`;

interface LogoGridProps {
	className?: string;
}

function LogoGrid({ className }: LogoGridProps) {
	const [animate, setAnimate] = useState(false);
	const [skipTransition, setSkipTransition] = useState(false);

	useEffect(() => {
		if (window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) {
			setSkipTransition(true);
			setAnimate(true);
			return;
		}
		const timer = setTimeout(() => setAnimate(true), 400);
		return () => clearTimeout(timer);
	}, []);

	return (
		<svg
			viewBox="-1600 -900 1600 900"
			preserveAspectRatio="xMaxYMax slice"
			className={cn("pointer-events-none", className)}
			aria-hidden="true"
			fill="none"
		>
			{/* Radial lines from origin (0,0) anchored at bottom-right */}
			{LINES.map(({ angle, opacity, delay, x2, y2 }) => {
				return (
					<line
						key={angle}
						x1={0}
						y1={0}
						x2={x2}
						y2={y2}
						stroke="currentColor"
						strokeWidth="1"
						pathLength="1"
						className={cn(
							"[stroke-dasharray:1]",
							!skipTransition &&
								"transition-[stroke-dashoffset] duration-[1800ms] ease-[cubic-bezier(0.4,0,0.2,1)]",
							animate ? "[stroke-dashoffset:0]" : "[stroke-dashoffset:1]",
						)}
						style={{
							opacity,
							transitionDelay:
								animate && !skipTransition ? `${delay}ms` : "0ms",
						}}
					/>
				);
			})}

			{/* Quarter-circle arc from logo mask geometry */}
			<path
				d={ARC_PATH}
				stroke="currentColor"
				strokeWidth="1"
				pathLength="1"
				className={cn(
					"[stroke-dasharray:1]",
					!skipTransition &&
						"transition-[stroke-dashoffset] duration-[2200ms] ease-[cubic-bezier(0.4,0,0.2,1)]",
					animate ? "[stroke-dashoffset:0]" : "[stroke-dashoffset:1]",
				)}
				style={{
					opacity: 0.12,
					transitionDelay: animate && !skipTransition ? "500ms" : "0ms",
				}}
			/>
		</svg>
	);
}

export { LogoGrid, type LogoGridProps };
