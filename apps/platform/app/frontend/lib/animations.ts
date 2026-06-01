/**
 * Animation utilities for micro-interactions
 */

/**
 * Trigger a shake animation on an element
 * Used for error feedback (e.g., rejected transaction)
 */
export function shakeElement(element: HTMLElement | null) {
	if (!element) return;
	element.classList.add("animate-shake");
	setTimeout(() => element.classList.remove("animate-shake"), 500);
}

/**
 * Trigger a pulse animation on an element
 * Used to draw attention (e.g., Max button when balance is insufficient)
 */
export function pulseElement(element: HTMLElement | null) {
	if (!element) return;
	element.classList.add("animate-pulse-once");
	setTimeout(() => element.classList.remove("animate-pulse-once"), 1000);
}

/**
 * Trigger a flash animation on an element
 * Used for error feedback (e.g., card border flash)
 */
export function flashElement(
	element: HTMLElement | null,
	color: "red" | "green" = "red",
) {
	if (!element) return;
	const className =
		color === "red" ? "animate-flash-red" : "animate-flash-green";
	element.classList.add(className);
	setTimeout(() => element.classList.remove(className), 500);
}
