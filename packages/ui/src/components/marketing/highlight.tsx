import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";

const highlightVariants = cva("", {
	variants: {
		tone: {
			primary: "text-primary",
			emerald: "text-accent-emerald",
			blue: "text-accent-blue",
			graphite: "text-accent-graphite",
		},
	},
	defaultVariants: {
		tone: "primary",
	},
});

interface HighlightProps
	extends React.HTMLAttributes<HTMLSpanElement>,
		VariantProps<typeof highlightVariants> {}

function Highlight({ tone, className, ...props }: HighlightProps) {
	return (
		<span className={cn(highlightVariants({ tone, className }))} {...props} />
	);
}

export { Highlight, highlightVariants, type HighlightProps };
