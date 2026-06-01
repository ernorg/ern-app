import { CircleNotch } from "@phosphor-icons/react";
import { cn } from "@ui/lib/utils";
import type * as React from "react";

function Spinner({
	className,
	...props
}: Omit<React.ComponentProps<typeof CircleNotch>, "ref">) {
	return (
		<CircleNotch
			aria-label="Loading"
			className={cn("animate-spin", className)}
			role="status"
			{...props}
		/>
	);
}

export { Spinner };
