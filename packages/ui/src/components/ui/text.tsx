import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";

const textVariants = cva("font-sans leading-relaxed", {
	variants: {
		size: {
			sm: "text-sm",
			base: "text-base",
			lg: "text-base sm:text-lg md:text-xl",
		},
		weight: {
			regular: "font-normal",
			medium: "font-medium",
		},
		tone: {
			default: "text-muted-foreground",
			subdued: "text-foreground/40",
		},
	},
	defaultVariants: {
		size: "base",
		weight: "regular",
		tone: "default",
	},
});

type TextTag = "p" | "span" | "div" | "li";

interface TextProps
	extends React.HTMLAttributes<HTMLElement>,
		VariantProps<typeof textVariants> {
	as?: TextTag;
}

function Text({
	as: Tag = "p",
	size,
	weight,
	tone,
	className,
	...props
}: TextProps) {
	return (
		<Tag
			className={cn(textVariants({ size, weight, tone, className }))}
			{...props}
		/>
	);
}

export { Text, textVariants, type TextProps };
