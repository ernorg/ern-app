import { Badge } from "ui";

const STATUS_MAP: Record<
	number,
	{ label: string; variant: "success" | "warning" | "destructive" }
> = {
	0: { label: "Active", variant: "success" },
	1: { label: "Paused", variant: "warning" },
	2: { label: "Exited", variant: "destructive" },
};

interface ProviderStatusBadgeProps {
	status: number;
}

export function ProviderStatusBadge({ status }: ProviderStatusBadgeProps) {
	const config = STATUS_MAP[status] ?? {
		label: `Unknown (${status})`,
		variant: "secondary" as const,
	};
	return <Badge variant={config.variant}>{config.label}</Badge>;
}
