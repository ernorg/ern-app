import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { Text } from "./text";

interface PageHeaderProps {
	/** Uppercase mono label above the title */
	eyebrow?: string;
	/** Page title rendered in the display font */
	title: string;
	/** Supporting text below the title */
	description?: string;
	/** Right-aligned slot for buttons, toggles, or controls */
	actions?: ReactNode;
	className?: string;
}

function PageHeader({
	eyebrow,
	title,
	description,
	actions,
	className,
}: PageHeaderProps) {
	return (
		<div
			className={cn(
				"flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between",
				className,
			)}
		>
			<div className="space-y-1">
				{eyebrow && <Eyebrow as="p">{eyebrow}</Eyebrow>}
				<Heading as="h1" size="md" weight="medium">
					{title}
				</Heading>
				{description && <Text size="sm">{description}</Text>}
			</div>
			{actions && (
				<div className="flex shrink-0 items-center gap-2">{actions}</div>
			)}
		</div>
	);
}

export { PageHeader, type PageHeaderProps };
