import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";

const eyebrowVariants = cva(
	"font-mono font-medium uppercase tracking-[0.12em]",
	{
		variants: {
			size: {
				sm: "text-[10px]",
				default: "text-[11px]",
			},
			tone: {
				default: "text-muted-foreground",
				primary: "text-primary",
				emerald: "text-accent-emerald",
				blue: "text-accent-blue",
				graphite: "text-accent-graphite",
				violet: "text-accent-violet",
				amber: "text-accent-amber",
				rose: "text-accent-rose",
			},
		},
		defaultVariants: {
			size: "default",
			tone: "default",
		},
	},
);

interface EyebrowProps
	extends React.HTMLAttributes<HTMLSpanElement>,
		VariantProps<typeof eyebrowVariants> {
	as?: "span" | "p" | "div" | "label" | "h1" | "h2" | "h3" | "h4" | "h5" | "h6";
	/** Adds hover transition for use inside interactive containers (links, buttons). Parent must have `group` class. */
	interactive?: boolean;
}

function Eyebrow({
	as: Tag = "span",
	size,
	tone,
	interactive,
	className,
	...props
}: EyebrowProps) {
	return (
		<Tag
			className={cn(
				eyebrowVariants({ size, tone }),
				interactive && "transition-colors group-hover:text-foreground",
				className,
			)}
			{...props}
		/>
	);
}

export { Eyebrow, eyebrowVariants, type EyebrowProps };
