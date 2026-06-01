"use client";

import { Checkbox as CheckboxPrimitive } from "@base-ui/react/checkbox";

import { cn } from "@ui/lib/utils";

function Checkbox({ className, ...props }: CheckboxPrimitive.Root.Props) {
	return (
		<CheckboxPrimitive.Root
			className={cn(
				"relative inline-flex size-5 shrink-0 items-center justify-center rounded-[5px] bg-foreground/6 outline-none inset-ring-1 inset-ring-foreground/12 transition-shadow focus-visible:ring-2 focus-visible:ring-primary/24 aria-invalid:inset-ring-destructive/36 focus-visible:aria-invalid:ring-2 focus-visible:aria-invalid:ring-destructive/48 data-disabled:opacity-64 sm:size-4.5",
				className,
			)}
			data-slot="checkbox"
			{...props}
		>
			<CheckboxPrimitive.Indicator
				className="absolute inset-0 flex items-center justify-center rounded-[5px] text-primary-foreground data-unchecked:hidden data-checked:bg-primary data-indeterminate:text-foreground"
				data-slot="checkbox-indicator"
				render={(props, state) => (
					<span {...props}>
						{state.indeterminate ? (
							<svg
								aria-hidden="true"
								className="size-4 sm:size-3.5"
								fill="none"
								focusable="false"
								height="24"
								stroke="currentColor"
								strokeLinecap="round"
								strokeLinejoin="round"
								strokeWidth="3"
								viewBox="0 0 24 24"
								width="24"
								xmlns="http://www.w3.org/2000/svg"
							>
								<path d="M5.252 12h13.496" />
							</svg>
						) : (
							<svg
								aria-hidden="true"
								className="size-4 sm:size-3.5"
								fill="none"
								focusable="false"
								height="24"
								stroke="currentColor"
								strokeLinecap="round"
								strokeLinejoin="round"
								strokeWidth="3"
								viewBox="0 0 24 24"
								width="24"
								xmlns="http://www.w3.org/2000/svg"
							>
								<path d="M5.252 12.7 10.2 18.63 18.748 5.37" />
							</svg>
						)}
					</span>
				)}
			/>
		</CheckboxPrimitive.Root>
	);
}

export { Checkbox };
