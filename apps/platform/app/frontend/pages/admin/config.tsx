"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import { ArrowLeft, FloppyDisk, Trash } from "@phosphor-icons/react";
import { type ReactNode, useState } from "react";
import {
	Badge,
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Label,
	Select,
	SelectContent,
	SelectItem,
	SelectTrigger,
	SelectValue,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";

interface Config {
	id: number;
	name: string;
	value: string;
	description: string | null;
	tag: string | null;
	possible_values: string[] | null;
	created_at: string;
	updated_at: string;
}

interface Version {
	id: number;
	event: string;
	whodunnit: string | null;
	whodunnit_user_id: number | null;
	object_changes: string | null;
	created_at: string;
}

interface PageProps {
	config: Config;
	versions: Version[];
}

function parseObjectChanges(
	objectChanges: string | null,
): Record<string, [string, string]> | null {
	if (!objectChanges) return null;
	try {
		// paper_trail stores changes as YAML, but we're getting it as JSON from the controller
		// The format is: { "field": ["old_value", "new_value"] }
		return JSON.parse(objectChanges);
	} catch {
		// If it's YAML format, try to parse it manually
		const changes: Record<string, [string, string]> = {};
		const lines = objectChanges.split("\n");
		let currentKey = "";
		const values: string[] = [];

		for (const line of lines) {
			if (line.startsWith("---")) continue;
			if (line.match(/^[a-z_]+:$/)) {
				if (currentKey && values.length === 2) {
					changes[currentKey] = [values[0], values[1]];
				}
				currentKey = line.replace(":", "");
				values.length = 0;
			} else if (line.startsWith("- ")) {
				values.push(line.replace("- ", "").replace(/^'|'$/g, ""));
			}
		}
		if (currentKey && values.length === 2) {
			changes[currentKey] = [values[0], values[1]];
		}
		return Object.keys(changes).length > 0 ? changes : null;
	}
}

function AdminConfig({ config, versions }: PageProps) {
	const { admin } = usePage<{ admin?: boolean }>().props;
	const readOnly = admin !== true;

	const [value, setValue] = useState(config.value);
	const [tag, setTag] = useState(config.tag || "");
	const [possibleValues, setPossibleValues] = useState(
		config.possible_values?.join(", ") || "",
	);
	const [isSubmitting, setIsSubmitting] = useState(false);
	const [isDeleting, setIsDeleting] = useState(false);

	const handleSubmit = (e: React.FormEvent) => {
		e.preventDefault();
		setIsSubmitting(true);

		const possibleValuesArray = possibleValues
			.split(",")
			.map((v) => v.trim())
			.filter((v) => v.length > 0);

		router.patch(
			`/admin/configs/${config.id}`,
			{
				config: {
					value,
					tag: tag.trim() || null,
					possible_values:
						possibleValuesArray.length > 0 ? possibleValuesArray : null,
				},
			},
			{
				onFinish: () => setIsSubmitting(false),
			},
		);
	};

	const handleDelete = () => {
		if (
			!confirm(
				`Are you sure you want to delete "${config.name}"? This action cannot be undone.`,
			)
		) {
			return;
		}

		setIsDeleting(true);
		router.delete(`/admin/configs/${config.id}`, {
			onFinish: () => setIsDeleting(false),
		});
	};

	const hasChanges =
		value !== config.value ||
		tag !== (config.tag || "") ||
		possibleValues !== (config.possible_values?.join(", ") || "");

	return (
		<>
			<Head title={`Admin - Config: ${config.name}`} />

			{/* Back button */}
			<div className="mb-4">
				<Link href="/admin/configs">
					<Button
						variant="ghost"
						size="sm"
						className="gap-2"
						data-admin-allowed
					>
						<ArrowLeft className="size-4" />
						Back to Configs
					</Button>
				</Link>
			</div>

			{/* Config Details & Edit */}
			<Card>
				<CardHeader>
					<CardTitle>Edit Config</CardTitle>
				</CardHeader>
				<CardContent>
					<form onSubmit={handleSubmit} className="space-y-6">
						<div className="space-y-2">
							<span className="text-sm font-medium text-muted-foreground">
								Name
							</span>
							<div className="flex items-center">
								<code className="text-sm font-mono bg-muted px-3 py-2 rounded-md">
									{config.name}
								</code>
							</div>
							{config.description && (
								<p className="text-sm text-muted-foreground">
									{config.description}
								</p>
							)}
						</div>

						<div className="space-y-2">
							<Label htmlFor="tag">Tag</Label>
							<Input
								id="tag"
								type="text"
								value={tag}
								onChange={(e) => setTag(e.target.value)}
								placeholder="e.g., general, feature-flags, limits"
								disabled={readOnly}
							/>
							<p className="text-xs text-muted-foreground">
								Group configs by tag in the config list
							</p>
						</div>

						<div className="space-y-2">
							<Label htmlFor="possible_values">Possible Values</Label>
							<Input
								id="possible_values"
								type="text"
								value={possibleValues}
								onChange={(e) => setPossibleValues(e.target.value)}
								placeholder="e.g., enabled, disabled, auto"
								disabled={readOnly}
							/>
							<p className="text-xs text-muted-foreground">
								Comma-separated list of allowed values. Leave empty to allow any
								value.
							</p>
						</div>

						<div className="space-y-2">
							<Label htmlFor="value">Value</Label>
							{(() => {
								const parsedPossibleValues = possibleValues
									.split(",")
									.map((v) => v.trim())
									.filter((v) => v.length > 0);

								const currentPossibleValues =
									parsedPossibleValues.length > 0
										? parsedPossibleValues
										: config.possible_values || [];

								if (currentPossibleValues.length > 0) {
									return (
										<Select
											value={value}
											onValueChange={(v) => v && setValue(v)}
											disabled={readOnly}
										>
											<SelectTrigger id="value" className="font-mono">
												<SelectValue placeholder="Select a value" />
											</SelectTrigger>
											<SelectContent>
												{currentPossibleValues.map((pv) => (
													<SelectItem key={pv} value={pv} className="font-mono">
														{pv}
													</SelectItem>
												))}
											</SelectContent>
										</Select>
									);
								}

								return (
									<Input
										id="value"
										type="text"
										value={value}
										onChange={(e) => setValue(e.target.value)}
										className="font-mono"
										disabled={readOnly}
									/>
								);
							})()}
						</div>

						<div className="flex items-center gap-4">
							<Button
								variant="solid"
								colorScheme="primary"
								type="submit"
								disabled={readOnly || !hasChanges || isSubmitting}
								className="gap-2"
								size="sm"
							>
								<FloppyDisk className="size-4" />
								{isSubmitting ? "Saving..." : "Save Changes"}
							</Button>
							{hasChanges && (
								<span className="text-sm text-muted-foreground">
									Unsaved changes
								</span>
							)}
						</div>

						<div className="pt-4 border-t text-sm text-muted-foreground space-y-1">
							<p>Created: {new Date(config.created_at).toLocaleString()}</p>
							<p>
								Last updated: {new Date(config.updated_at).toLocaleString()}
							</p>
						</div>
					</form>

					<div className="mt-6 pt-6 border-t">
						<Button
							variant="solid"
							colorScheme="destructive"
							onClick={handleDelete}
							disabled={readOnly || isDeleting}
							className="gap-2"
							size="sm"
						>
							<Trash className="size-4" />
							{isDeleting ? "Deleting..." : "Delete Config"}
						</Button>
					</div>
				</CardContent>
			</Card>

			{/* Version History */}
			<Card>
				<CardHeader>
					<CardTitle>Version History ({versions.length})</CardTitle>
					<p className="text-sm text-muted-foreground">
						All changes made to this config
					</p>
				</CardHeader>
				<CardContent>
					{versions.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No version history available
						</p>
					) : (
						<div className="space-y-4">
							{versions
								.toSorted(
									(a, b) =>
										new Date(b.created_at).getTime() -
										new Date(a.created_at).getTime(),
								)
								.map((version) => {
									const changes = parseObjectChanges(version.object_changes);
									return (
										<div
											key={version.id}
											className="border rounded-lg p-4 space-y-2"
										>
											<div className="flex items-center justify-between">
												<div className="flex items-center gap-2">
													<Badge
														variant={
															version.event === "create"
																? "default"
																: "secondary"
														}
													>
														{version.event}
													</Badge>
													{version.whodunnit && (
														<span className="text-sm text-muted-foreground">
															by{" "}
															<span className="font-medium">
																{version.whodunnit}
															</span>
														</span>
													)}
												</div>
												<span className="text-sm text-muted-foreground">
													{new Date(version.created_at).toLocaleString()}
												</span>
											</div>

											{changes && (
												<div className="mt-2 space-y-1">
													{Object.entries(changes).map(
														([field, [oldVal, newVal]]) => (
															<div key={field} className="text-sm">
																<span className="font-medium">{field}:</span>{" "}
																{version.event === "create" ? (
																	<code className="bg-success/15 text-success-foreground px-1 rounded">
																		{newVal}
																	</code>
																) : (
																	<>
																		<code className="bg-destructive/15 text-destructive-foreground px-1 rounded line-through">
																			{oldVal}
																		</code>
																		{" → "}
																		<code className="bg-success/15 text-success-foreground px-1 rounded">
																			{newVal}
																		</code>
																	</>
																)}
															</div>
														),
													)}
												</div>
											)}
										</div>
									);
								})}
						</div>
					)}
				</CardContent>
			</Card>
		</>
	);
}

AdminConfig.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminConfig;
