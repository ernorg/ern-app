"use client";

import { Minus } from "@phosphor-icons/react";
import { cn } from "@ui/lib/utils";
import { OTPInput, OTPInputContext } from "input-otp";
import * as React from "react";

function InputOTP({
	className,
	containerClassName,
	...props
}: React.ComponentProps<typeof OTPInput> & {
	containerClassName?: string;
}) {
	return (
		<OTPInput
			className={cn("disabled:cursor-not-allowed", className)}
			containerClassName={cn(
				"cn-input-otp flex items-center has-disabled:opacity-50",
				containerClassName,
			)}
			data-slot="input-otp"
			spellCheck={false}
			{...props}
		/>
	);
}

function InputOTPGroup({ className, ...props }: React.ComponentProps<"div">) {
	return (
		<div
			className={cn("flex items-center gap-2", className)}
			data-slot="input-otp-group"
			{...props}
		/>
	);
}

function InputOTPSlot({
	index,
	className,
	...props
}: React.ComponentProps<"div"> & {
	index: number;
}) {
	const inputOTPContext = React.useContext(OTPInputContext);
	const { char, hasFakeCaret, isActive } = inputOTPContext?.slots[index] ?? {};

	return (
		<div
			className={cn(
				"relative flex size-12 items-center justify-center rounded-lg bg-foreground/5 text-base font-medium outline-none inset-ring-1 inset-ring-foreground/8 transition-all aria-invalid:inset-ring-destructive/36 data-[active=true]:ring-2 data-[active=true]:ring-primary/24 data-[active=true]:aria-invalid:ring-2 data-[active=true]:aria-invalid:ring-destructive/48 sm:size-11",
				className,
			)}
			data-active={isActive}
			data-slot="input-otp-slot"
			{...props}
		>
			{char}
			{hasFakeCaret && (
				<div className="pointer-events-none absolute inset-0 flex items-center justify-center">
					<div className="h-5 w-px animate-caret-blink bg-foreground duration-1000" />
				</div>
			)}
		</div>
	);
}

function InputOTPSeparator({ ...props }: React.ComponentProps<"div">) {
	return (
		<div
			className="flex items-center [&_svg:not([class*='size-'])]:size-4"
			data-slot="input-otp-separator"
			{...props}
		>
			<hr className="sr-only" />
			<Minus aria-hidden="true" />
		</div>
	);
}

export { InputOTP, InputOTPGroup, InputOTPSlot, InputOTPSeparator };
