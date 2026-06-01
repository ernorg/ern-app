import confetti from "canvas-confetti";

/**
 * Fire a celebratory confetti burst for successful deposits
 */
export function fireDepositConfetti() {
	// Fire from center with golden/green colors
	confetti({
		particleCount: 100,
		spread: 70,
		origin: { y: 0.6 },
		colors: ["#10b981", "#34d399", "#6ee7b7", "#fbbf24", "#fcd34d"],
		disableForReducedMotion: true,
	});
}

/**
 * Fire a subtle confetti for withdrawals
 */
export function fireWithdrawConfetti() {
	confetti({
		particleCount: 50,
		spread: 50,
		origin: { y: 0.6 },
		colors: ["#3b82f6", "#60a5fa", "#93c5fd"],
		disableForReducedMotion: true,
	});
}

/**
 * Fire confetti for claiming yield (Bitcoin themed)
 */
export function fireClaimConfetti() {
	// Fire from left and right
	const fire = (particleRatio: number, opts: confetti.Options) => {
		confetti({
			...opts,
			particleCount: Math.floor(80 * particleRatio),
			disableForReducedMotion: true,
		});
	};

	// Bitcoin orange colors
	fire(0.25, {
		spread: 26,
		startVelocity: 55,
		origin: { x: 0.2, y: 0.7 },
		colors: ["#f7931a", "#ff9500", "#ffb347"],
	});
	fire(0.2, {
		spread: 60,
		origin: { x: 0.8, y: 0.7 },
		colors: ["#f7931a", "#ff9500", "#ffb347"],
	});
	fire(0.35, {
		spread: 100,
		decay: 0.91,
		origin: { x: 0.5, y: 0.7 },
		colors: ["#f7931a", "#ff9500", "#ffb347", "#ffd700"],
	});
}
