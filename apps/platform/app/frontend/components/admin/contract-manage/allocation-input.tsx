import { Input, Label } from "ui";

interface AllocationInputProps {
	providers: readonly string[];
	values: string[];
	onChange: (values: string[]) => void;
	/** Per-provider bps hints (e.g. current on-chain targetAllocation). */
	placeholders?: readonly string[];
	disabled?: boolean;
}

export function AllocationInput({
	providers,
	values,
	onChange,
	placeholders,
	disabled,
}: AllocationInputProps) {
	const effectiveBps = (i: number) =>
		Number.parseInt((values[i] || placeholders?.[i] || "").trim(), 10) || 0;
	const sum = providers.reduce((acc, _, i) => acc + effectiveBps(i), 0);
	const isValid = sum === 10_000;

	const handleChange = (index: number, value: string) => {
		const next = [...values];
		next[index] = value;
		onChange(next);
	};

	return (
		<div className="space-y-2">
			{providers.map((provider, i) => (
				<div key={provider} className="flex items-center gap-3">
					<Label className="w-32 truncate font-mono text-xs">{provider}</Label>
					<Input
						type="number"
						min="0"
						max="10000"
						value={values[i] ?? ""}
						onChange={(e) => handleChange(i, e.target.value)}
						disabled={disabled}
						placeholder={placeholders?.[i] ?? "2500"}
						className="w-24 font-mono text-sm"
					/>
					<span className="text-xs text-muted-foreground">bps</span>
				</div>
			))}
			<p
				className={`text-xs font-mono ${isValid ? "text-success" : "text-destructive"}`}
			>
				Total: {sum} / 10000 {isValid ? "✓" : "(must equal 10000)"}
			</p>
		</div>
	);
}
