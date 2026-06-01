import { useEffect } from "react";
import {
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Skeleton,
	Tooltip,
	TooltipContent,
	TooltipTrigger,
} from "ui";
import type { Abi, Address } from "viem";
import { useReadContract } from "wagmi";

interface ContractReadCardProps {
	label: string;
	address: Address;
	abi: Abi;
	functionName: string;
	args?: readonly unknown[];
	chainId?: number;
	formatValue?: (value: unknown) => string;
	refreshInterval?: number;
	tooltip?: string;
}

export function ContractReadCard({
	label,
	address,
	abi,
	functionName,
	args,
	chainId,
	formatValue,
	refreshInterval = 15_000,
	tooltip,
}: ContractReadCardProps) {
	const { data, isLoading, isError, refetch } = useReadContract({
		address,
		abi,
		functionName,
		args,
		chainId,
	});

	useEffect(() => {
		if (refreshInterval <= 0) return;
		const interval = setInterval(() => refetch(), refreshInterval);
		return () => clearInterval(interval);
	}, [refetch, refreshInterval]);

	const displayValue = (() => {
		if (isLoading) return null;
		if (isError) return "Error";
		if (data === undefined || data === null) return "-";
		if (formatValue) return formatValue(data);
		return String(data);
	})();

	const labelElement = tooltip ? (
		<Tooltip>
			<TooltipTrigger
				render={
					<button
						type="button"
						className="cursor-help underline decoration-dotted underline-offset-4"
					/>
				}
			>
				{label}
			</TooltipTrigger>
			<TooltipContent>{tooltip}</TooltipContent>
		</Tooltip>
	) : (
		label
	);

	return (
		<Card>
			<CardHeader className="pb-2">
				<CardTitle className="text-sm font-medium text-muted-foreground">
					{labelElement}
				</CardTitle>
			</CardHeader>
			<CardContent>
				{isLoading ? (
					<Skeleton className="h-6 w-24" />
				) : (
					<p className="font-mono text-lg font-semibold">{displayValue}</p>
				)}
			</CardContent>
		</Card>
	);
}
