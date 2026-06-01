/**
 * Format seconds to human-readable time string
 * @param seconds Number of seconds
 * @returns Formatted time string (e.g., "2d", "2h 30m", "45m", "" for 0)
 */
export function formatTimeRemaining(seconds: number): string {
	if (seconds <= 0) return "";

	const days = Math.floor(seconds / 86400);
	const hours = Math.floor((seconds % 86400) / 3600);
	const minutes = Math.floor((seconds % 3600) / 60);

	if (days > 0) {
		// Only show hours if non-zero
		return hours > 0 ? `${days}d ${hours}h` : `${days}d`;
	}
	if (hours > 0) {
		// Only show minutes if non-zero
		return minutes > 0 ? `${hours}h ${minutes}m` : `${hours}h`;
	}
	return `${minutes}m`;
}

/**
 * Format seconds to countdown string with more precision
 * @param seconds Number of seconds
 * @returns Formatted countdown (e.g., "02:30:15")
 */
export function formatCountdown(seconds: number): string {
	if (seconds <= 0) return "00:00:00";

	const hours = Math.floor(seconds / 3600);
	const minutes = Math.floor((seconds % 3600) / 60);
	const secs = seconds % 60;

	return [hours, minutes, secs]
		.map((v) => v.toString().padStart(2, "0"))
		.join(":");
}

/**
 * Format a date to "time ago" words
 * @param date Date string or Date object
 * @returns Human-readable time ago (e.g., "just now", "5m ago", "2h ago")
 */
export function formatTimeAgo(date: string | Date): string {
	const now = Date.now();
	const then =
		typeof date === "string" ? new Date(date).getTime() : date.getTime();
	const seconds = Math.floor((now - then) / 1000);

	if (seconds < 60) return "just now";

	const minutes = Math.floor(seconds / 60);
	if (minutes < 60) return `${minutes}m ago`;

	const hours = Math.floor(minutes / 60);
	if (hours < 24) return `${hours}h ago`;

	const days = Math.floor(hours / 24);
	return `${days}d ago`;
}
