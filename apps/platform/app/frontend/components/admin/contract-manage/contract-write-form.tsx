import { ArrowSquareOut } from "@phosphor-icons/react";
import { useEffect, useRef, useState } from "react";
import {
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Label,
} from "ui";
import type { Hash } from "viem";
import { useChainId } from "wagmi";
import { getExplorerTxUrl } from "@/lib/explorer-urls";
import { useTransactionFlow } from "@/onchain/hooks/use-transaction-flow";
import type { TransactionState } from "@/onchain/types";

type AdminContractTxFlowForError = {
	isError: boolean;
	errorKey: string | null;
	state: TransactionState;
};

/** Best-effort text from the tx flow (viem shortMessage / Error.message / i18n key). */
function adminContractTxFlowErrorText(
	flow: AdminContractTxFlowForError,
): string | null {
	if (!flow.isError) return null;
	if (flow.state.status === "error") {
		const err = flow.state.error as Error & { shortMessage?: string };
		if (typeof err.shortMessage === "string") {
			const s = err.shortMessage.trim();
			if (s) return s;
		}
		const m = flow.state.error.message?.trim();
		if (m) return m;
	}
	const k = flow.errorKey?.trim();
	return k || null;
}

export function TransactionFlowErrorBanner({
	flow,
	isRetryable,
	onReset,
}: {
	flow: AdminContractTxFlowForError;
	isRetryable: boolean;
	onReset: () => void;
}) {
	const text = adminContractTxFlowErrorText(flow);
	if (!text) return null;
	return (
		<div className="space-y-1">
			<p className="whitespace-pre-wrap break-words text-xs text-destructive">
				Error: {text}
			</p>
			{isRetryable && (
				<Button type="button" variant="soft" size="sm" onClick={onReset}>
					Try Again
				</Button>
			)}
		</div>
	);
}

interface FieldConfig {
	name: string;
	label: string;
	type?: "text" | "number";
	placeholder?: string;
}

interface ContractWriteFormProps {
	title: string;
	description?: string;
	fields: FieldConfig[];
	onSubmit: (values: Record<string, string>) => Promise<Hash | Hash[]>;
	submitLabel?: string;
	onSuccess?: () => void;
}

export function ContractWriteForm({
	title,
	description,
	fields,
	onSubmit,
	submitLabel = "Execute",
	onSuccess,
}: ContractWriteFormProps) {
	const [values, setValues] = useState<Record<string, string>>(() =>
		Object.fromEntries(fields.map((f) => [f.name, ""])),
	);

	const chainId = useChainId();
	const txFlow = useTransactionFlow();
	const successHandledRef = useRef(false);

	const handleSubmit = async (e: React.FormEvent) => {
		e.preventDefault();
		successHandledRef.current = false;
		await txFlow.execute({}, () => onSubmit(values));
	};

	useEffect(() => {
		if (txFlow.isSuccess && !successHandledRef.current) {
			successHandledRef.current = true;
			onSuccess?.();
		}
	}, [txFlow.isSuccess, onSuccess]);

	const handleChange = (name: string, value: string) => {
		setValues((prev) => ({ ...prev, [name]: value }));
	};

	return (
		<Card>
			<CardHeader className="pb-3">
				<CardTitle className="text-sm font-medium">{title}</CardTitle>
				{description && (
					<p className="text-xs text-muted-foreground">{description}</p>
				)}
			</CardHeader>
			<CardContent>
				<form onSubmit={handleSubmit} className="space-y-3">
					{fields.map((field) => (
						<div key={field.name} className="space-y-1">
							<Label htmlFor={field.name} className="text-xs">
								{field.label}
							</Label>
							<Input
								id={field.name}
								type={field.type ?? "text"}
								placeholder={field.placeholder}
								value={values[field.name]}
								onChange={(e) => handleChange(field.name, e.target.value)}
								disabled={txFlow.isPending}
								className="font-mono text-sm"
							/>
						</div>
					))}

					<Button
						variant="solid"
						colorScheme="primary"
						type="submit"
						size="sm"
						disabled={txFlow.isPending}
						className="w-full"
					>
						{txFlow.isWaitingSignature
							? "Sign in Wallet..."
							: txFlow.isConfirming
								? "Confirming..."
								: submitLabel}
					</Button>

					{txFlow.isSuccess &&
						txFlow.hash &&
						(() => {
							const txUrl = getExplorerTxUrl(txFlow.hash, chainId);
							return txUrl ? (
								<a
									href={txUrl}
									target="_blank"
									rel="noopener noreferrer"
									className="inline-flex items-center gap-1 text-xs text-success font-mono break-all hover:underline"
								>
									Tx: {txFlow.hash}
									<ArrowSquareOut className="size-3 shrink-0" />
								</a>
							) : (
								<p className="text-xs text-success font-mono break-all">
									Tx: {txFlow.hash}
								</p>
							);
						})()}

					<TransactionFlowErrorBanner
						flow={{
							isError: txFlow.isError,
							errorKey: txFlow.errorKey,
							state: txFlow.state,
						}}
						isRetryable={txFlow.isRetryable}
						onReset={txFlow.reset}
					/>
				</form>
			</CardContent>
		</Card>
	);
}
