import { Shield } from "@phosphor-icons/react";
import { cn } from "@/lib/utils";

interface AuditBadgeProps {
	/** Translation text — e.g. "Audited by Halborn & CREED" (v1) or "Audited by Pashov Audit Group" (v2) */
	label: string;
	/** Optional className for styling */
	className?: string;
}

/**
 * Shared audit badge component
 * Links to audit reports repository
 */
export function AuditBadge({ label, className }: AuditBadgeProps) {
	return (
		<a
			href="https://github.com/ernorg/audits/"
			target="_blank"
			rel="noopener noreferrer"
			className={cn(
				"inline-flex items-center gap-1.5 text-xs text-muted-foreground transition-colors hover:text-foreground",
				className,
			)}
		>
			<Shield className="size-3.5 text-success" />
			<span>{label}</span>
		</a>
	);
}
