import { Head, usePage } from "@inertiajs/react";
import type { ReactNode } from "react";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
	Badge,
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Select,
	SelectContent,
	SelectItem,
	SelectTrigger,
	SelectValue,
	Tabs,
	TabsContent,
	TabsList,
	TabsTrigger,
	Textarea,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";

interface LocaleMeta {
	code: string;
	name: string;
	isRtl: boolean;
}

interface TranslationsData {
	sourceLocale: string;
	locales: LocaleMeta[];
	files: Record<string, Record<string, string>>;
	analysis: {
		totalKeys: number;
		missingKeysByLocale: Record<string, string[]>;
		extraKeysByLocale: Record<string, string[]>;
	};
}

interface PendingChange {
	locale: string;
	key: string;
	oldValue: string;
	newValue: string;
}

interface CopyCollection {
	id: string;
	label: string;
	keys: string[];
}

const PLATFORM_PREFIX = "platform.";
const ALL_PLATFORM_NAMESPACE_ID = "__all__";

const TERMINAL_TASK_STATUSES = new Set([
	"COMPLETED",
	"CANCELED",
	"CANCELLED",
	"FAILED",
	"CRASHED",
	"TIMED_OUT",
	"SYSTEM_FAILURE",
]);

const COLLECTION_LABEL_OVERRIDES: Record<string, string> = {
	all: "All Copy",
	brand: "Brand",
	common: "Common",
	pages_about: "About",
	pages_error: "Errors",
	pages_home: "Home",
	pages_legal: "Legal",
	pages_not: "Not Found",
	pages_privacy: "Privacy Policy",
	pages_share: "Share & Earn",
	pages_terms: "Terms",
	components_faq: "FAQ",
};

function buildChangeId(locale: string, key: string) {
	return `${locale}::${key}`;
}

function titleize(value: string) {
	return value
		.split("_")
		.filter(Boolean)
		.map((w) =>
			w === "faq"
				? "FAQ"
				: w.length <= 2
					? w.toUpperCase()
					: w[0].toUpperCase() + w.slice(1),
		)
		.join(" ");
}

function isPlatformKey(key: string) {
	return key.startsWith(PLATFORM_PREFIX);
}

function getMarketingCollectionId(key: string) {
	const [root, group] = key.split("_");
	if (root === "brand") return "brand";
	if (root === "common") return "common";
	if (root === "pages" && group) return `pages_${group}`;
	if (root === "components" && group) return `components_${group}`;
	return root || "other";
}

function getMarketingCollectionLabel(id: string) {
	if (COLLECTION_LABEL_OVERRIDES[id]) return COLLECTION_LABEL_OVERRIDES[id];
	const [root, ...rest] = id.split("_");
	if (root === "pages" || root === "components")
		return titleize(rest.join("_"));
	return titleize(id);
}

function getMarketingCollectionWeight(id: string) {
	if (id === "all") return 0;
	if (id.startsWith("pages_")) return 1;
	if (id.startsWith("components_")) return 2;
	if (id === "brand") return 3;
	if (id === "common") return 4;
	return 5;
}

interface PlatformNamespace {
	id: string;
	label: string;
	keys: string[];
	children: PlatformNamespace[];
}

function buildPlatformNamespaces(keys: string[]): PlatformNamespace[] {
	const topLevel = new Map<string, string[]>();
	for (const key of keys) {
		const stripped = key.slice(PLATFORM_PREFIX.length);
		const firstDot = stripped.indexOf(".");
		const ns = firstDot === -1 ? stripped : stripped.slice(0, firstDot);
		const arr = topLevel.get(ns) ?? [];
		arr.push(key);
		topLevel.set(ns, arr);
	}

	return Array.from(topLevel.entries())
		.map(([ns, nsKeys]) => {
			const childMap = new Map<string, string[]>();
			for (const key of nsKeys) {
				const stripped = key.slice(PLATFORM_PREFIX.length + ns.length + 1);
				const nextDot = stripped.indexOf(".");
				const child = nextDot === -1 ? stripped : stripped.slice(0, nextDot);
				const arr = childMap.get(child) ?? [];
				arr.push(key);
				childMap.set(child, arr);
			}

			const children = Array.from(childMap.entries())
				.map(([childNs, childKeys]) => ({
					id: `${ns}.${childNs}`,
					label: titleize(childNs),
					keys: childKeys,
					children: [],
				}))
				.sort((a, b) => a.label.localeCompare(b.label));

			return { id: ns, label: titleize(ns), keys: nsKeys, children };
		})
		.sort((a, b) => a.label.localeCompare(b.label));
}

function buildMarketingCollections(keys: string[]): CopyCollection[] {
	const grouped = new Map<string, string[]>();
	for (const key of keys) {
		const id = getMarketingCollectionId(key);
		const arr = grouped.get(id) ?? [];
		arr.push(key);
		grouped.set(id, arr);
	}

	const resolved = Array.from(grouped.entries())
		.map(([id, colKeys]) => ({
			id,
			label: getMarketingCollectionLabel(id),
			keys: colKeys,
		}))
		.sort((a, b) => {
			const w =
				getMarketingCollectionWeight(a.id) - getMarketingCollectionWeight(b.id);
			return w !== 0 ? w : a.label.localeCompare(b.label);
		});

	return [{ id: "all", label: "All Copy", keys }, ...resolved];
}

async function apiFetch(path: string, options: RequestInit = {}) {
	const csrfToken = document.querySelector<HTMLMetaElement>(
		'meta[name="csrf-token"]',
	)?.content;
	const response = await fetch(path, {
		...options,
		headers: {
			"Content-Type": "application/json",
			...(csrfToken ? { "X-CSRF-Token": csrfToken } : {}),
			...options.headers,
		},
	});
	if (!response.ok) {
		const body = await response.text().catch(() => "");
		throw new Error(`API error ${response.status}: ${body}`);
	}
	return response.json();
}

function getInitialParams() {
	const params = new URLSearchParams(window.location.search);
	return {
		tab: (params.get("tab") === "platform" ? "platform" : "marketing") as
			| "marketing"
			| "platform",
		locale: params.get("locale") || "en",
		key: params.get("key") || "",
	};
}

function AdminTranslations() {
	const { translations_data: initialData } = usePage<
		{ translations_data?: TranslationsData } & Record<string, unknown>
	>().props;
	const initialParams = useMemo(getInitialParams, []);

	const [data, setData] = useState<TranslationsData | null>(
		initialData?.files ? initialData : null,
	);
	const [isLoading, setIsLoading] = useState(!data);
	const [error, setError] = useState<string | null>(null);

	const [activeTab, setActiveTab] = useState<"marketing" | "platform">(
		initialParams.tab,
	);
	const [activeLocale, setActiveLocale] = useState(initialParams.locale);
	const [activeCollectionId, setActiveCollectionId] = useState("all");
	const [activePlatformNs, setActivePlatformNs] = useState<string | null>(null);
	const [activePlatformChild, setActivePlatformChild] = useState<string | null>(
		null,
	);
	const [listQuery, setListQuery] = useState("");
	const [activeKey, setActiveKey] = useState(initialParams.key);
	const [pendingChanges, setPendingChanges] = useState<
		Map<string, PendingChange>
	>(new Map());
	const [isSaving, setIsSaving] = useState(false);
	const [isTranslating, setIsTranslating] = useState(false);
	const [translationTaskId, setTranslationTaskId] = useState<string | null>(
		null,
	);
	const [translationTaskStatus, setTranslationTaskStatus] = useState<
		string | null
	>(null);
	const [deleteConfirmKey, setDeleteConfirmKey] = useState<string | null>(null);

	const lastKeyRef = useRef(activeKey);
	if (activeKey) lastKeyRef.current = activeKey;

	// biome-ignore lint/correctness/useExhaustiveDependencies: reset delete confirm when active key changes
	useEffect(() => {
		setDeleteConfirmKey(null);
	}, [activeKey]);

	useEffect(() => {
		const params = new URLSearchParams();
		if (activeTab !== "marketing") params.set("tab", activeTab);
		if (activeLocale !== "en") params.set("locale", activeLocale);
		const keyForUrl = activeKey || lastKeyRef.current;
		if (keyForUrl) params.set("key", keyForUrl);
		const qs = params.toString();
		const url = qs
			? `${window.location.pathname}?${qs}`
			: window.location.pathname;
		window.history.replaceState(null, "", url);
	}, [activeTab, activeLocale, activeKey]);

	const hasDataRef = useRef(!!data);
	hasDataRef.current = !!data;

	const refresh = useCallback(async () => {
		if (!hasDataRef.current) setIsLoading(true);
		setError(null);
		try {
			const res = await apiFetch("/admin/translations", {
				headers: { Accept: "application/json" },
			});
			const payload = res.data;
			setData(payload?.files ? payload : payload?.data);
		} catch (e) {
			setError(e instanceof Error ? e.message : "Failed to load translations");
		} finally {
			setIsLoading(false);
		}
	}, []);

	useEffect(() => {
		if (!data) void refresh();
	}, [data, refresh]);

	const sourceLocale = data?.sourceLocale ?? "en";
	const locales = data?.locales ?? [];

	const activeLocaleMeta = useMemo(
		() => locales.find((l) => l.code === activeLocale) ?? null,
		[activeLocale, locales],
	);

	const sourceMessages = useMemo(
		() => (data ? (data.files[sourceLocale] ?? {}) : {}),
		[data, sourceLocale],
	);

	const allKeys = useMemo(
		() => Object.keys(sourceMessages).sort((a, b) => a.localeCompare(b)),
		[sourceMessages],
	);

	const marketingKeys = useMemo(
		() => allKeys.filter((k) => !isPlatformKey(k)),
		[allKeys],
	);
	const platformKeys = useMemo(() => allKeys.filter(isPlatformKey), [allKeys]);

	const marketingCollections = useMemo<CopyCollection[]>(() => {
		if (!data) return [];
		return buildMarketingCollections(marketingKeys);
	}, [data, marketingKeys]);

	const platformNamespaces = useMemo<PlatformNamespace[]>(() => {
		if (!data || platformKeys.length === 0) return [];
		const namespaces = buildPlatformNamespaces(platformKeys);
		return [
			{
				id: ALL_PLATFORM_NAMESPACE_ID,
				label: "All",
				keys: platformKeys,
				children: [],
			},
			...namespaces,
		];
	}, [data, platformKeys]);

	const initializedRef = useRef(false);

	useEffect(() => {
		if (initializedRef.current) return;
		const defaultMarketingId = marketingCollections[0]?.id;
		const defaultPlatformId = platformNamespaces[0]?.id ?? null;
		if (!defaultMarketingId && !defaultPlatformId) return;
		initializedRef.current = true;

		const restoredKey = initialParams.key;
		if (restoredKey && !isPlatformKey(restoredKey)) {
			const matchId = getMarketingCollectionId(restoredKey);
			const found = marketingCollections.find((c) => c.id === matchId);
			setActiveCollectionId(found ? matchId : (defaultMarketingId ?? "all"));
		} else if (defaultMarketingId) {
			setActiveCollectionId(defaultMarketingId);
		}

		if (restoredKey && isPlatformKey(restoredKey)) {
			const stripped = restoredKey.slice(PLATFORM_PREFIX.length);
			const topNs = stripped.split(".")[0];
			const match = platformNamespaces.find((ns) => ns.id === topNs);
			setActivePlatformNs(match?.id ?? defaultPlatformId);
		} else {
			setActivePlatformNs(defaultPlatformId);
		}
		setActivePlatformChild(null);
	}, [marketingCollections, platformNamespaces, initialParams.key]);

	const activePlatformNamespace = useMemo(
		() => platformNamespaces.find((ns) => ns.id === activePlatformNs) ?? null,
		[activePlatformNs, platformNamespaces],
	);

	const activeMarketingCollection = useMemo(
		() =>
			marketingCollections.find((c) => c.id === activeCollectionId) ??
			marketingCollections[0] ??
			null,
		[activeCollectionId, marketingCollections],
	);

	const missingKeys = useMemo(() => {
		if (!data || activeLocale === sourceLocale) return new Set<string>();
		return new Set(data.analysis.missingKeysByLocale[activeLocale] ?? []);
	}, [activeLocale, data, sourceLocale]);

	const getBaseValue = useCallback(
		(locale: string, key: string) => data?.files[locale]?.[key] ?? "",
		[data],
	);

	const getCurrentValue = useCallback(
		(locale: string, key: string) =>
			pendingChanges.get(buildChangeId(locale, key))?.newValue ??
			getBaseValue(locale, key),
		[getBaseValue, pendingChanges],
	);

	const sortKeysByEnglish = useCallback(
		(keys: string[]) =>
			[...keys].sort((a, b) => {
				const av = getBaseValue(sourceLocale, a) || a;
				const bv = getBaseValue(sourceLocale, b) || b;
				return av.localeCompare(bv, undefined, { sensitivity: "base" });
			}),
		[getBaseValue, sourceLocale],
	);

	const platformFilteredKeys = useMemo(() => {
		if (!activePlatformNamespace) return [];
		const keys = activePlatformChild
			? (activePlatformNamespace.children.find(
					(c) => c.id === activePlatformChild,
				)?.keys ?? [])
			: activePlatformNamespace.keys;
		const q = listQuery.trim().toLowerCase();
		const filtered = q
			? keys.filter((key) => {
					const en = getBaseValue(sourceLocale, key);
					const loc = getBaseValue(activeLocale, key);
					return (
						key.toLowerCase().includes(q) ||
						en.toLowerCase().includes(q) ||
						loc.toLowerCase().includes(q)
					);
				})
			: keys;
		return sortKeysByEnglish(filtered);
	}, [
		activePlatformChild,
		activePlatformNamespace,
		activeLocale,
		getBaseValue,
		listQuery,
		sortKeysByEnglish,
		sourceLocale,
	]);

	const marketingFilteredKeys = useMemo(() => {
		if (!activeMarketingCollection) return [];
		const keys = activeMarketingCollection.keys;
		const q = listQuery.trim().toLowerCase();
		const filtered = q
			? keys.filter((key) => {
					const en = getBaseValue(sourceLocale, key);
					const loc = getBaseValue(activeLocale, key);
					return (
						key.toLowerCase().includes(q) ||
						en.toLowerCase().includes(q) ||
						loc.toLowerCase().includes(q)
					);
				})
			: keys;
		return sortKeysByEnglish(filtered);
	}, [
		activeMarketingCollection,
		activeLocale,
		getBaseValue,
		listQuery,
		sortKeysByEnglish,
		sourceLocale,
	]);

	const filteredKeys =
		activeTab === "marketing" ? marketingFilteredKeys : platformFilteredKeys;

	useEffect(() => {
		if (filteredKeys.length === 0) return;
		if (!activeKey || !filteredKeys.includes(activeKey))
			setActiveKey(filteredKeys[0]);
	}, [activeKey, filteredKeys]);

	const activeEnglishValue = useMemo(
		() => (activeKey ? getCurrentValue(sourceLocale, activeKey) : ""),
		[activeKey, getCurrentValue, sourceLocale],
	);
	const activeLocaleValue = useMemo(
		() => (activeKey ? getCurrentValue(activeLocale, activeKey) : ""),
		[activeKey, activeLocale, getCurrentValue],
	);
	const isActiveMissing = useMemo(() => {
		if (!activeKey || activeLocale === sourceLocale) return false;
		return missingKeys.has(activeKey) || activeLocaleValue.trim().length === 0;
	}, [activeKey, activeLocale, activeLocaleValue, missingKeys, sourceLocale]);

	const englishChangedMessages = useMemo(() => {
		if (!data) return {};
		return Object.fromEntries(
			Array.from(pendingChanges.values())
				.filter((c) => c.locale === sourceLocale)
				.map((c) => [c.key, c.newValue]),
		);
	}, [data, pendingChanges, sourceLocale]);

	const englishChangedCount = Object.keys(englishChangedMessages).length;
	const pendingCount = pendingChanges.size;

	const activeCollectionKeys = useMemo(() => {
		if (activeTab === "marketing") return activeMarketingCollection?.keys ?? [];
		if (!activePlatformNamespace) return [];
		return activePlatformChild
			? (activePlatformNamespace.children.find(
					(c) => c.id === activePlatformChild,
				)?.keys ?? [])
			: activePlatformNamespace.keys;
	}, [
		activeTab,
		activeMarketingCollection,
		activePlatformNamespace,
		activePlatformChild,
	]);

	const missingInCollection = useMemo(() => {
		if (
			!data ||
			activeCollectionKeys.length === 0 ||
			activeLocale === sourceLocale
		)
			return [];
		return activeCollectionKeys.filter((key) => {
			const v = getCurrentValue(activeLocale, key);
			return missingKeys.has(key) || v.trim().length === 0;
		});
	}, [
		activeCollectionKeys,
		activeLocale,
		data,
		getCurrentValue,
		missingKeys,
		sourceLocale,
	]);

	const handleValueChange = useCallback(
		(locale: string, key: string, value: string) => {
			if (!data) return;
			const oldValue = data.files[locale]?.[key] ?? "";
			const changeId = buildChangeId(locale, key);
			setPendingChanges((prev) => {
				const next = new Map(prev);
				if (value === oldValue) {
					next.delete(changeId);
				} else {
					next.set(changeId, { locale, key, oldValue, newValue: value });
				}
				return next;
			});
		},
		[data],
	);

	const handleSaveChanges = useCallback(async () => {
		if (!data || pendingCount === 0) return;
		setIsSaving(true);
		const changes = Array.from(pendingChanges.values()).map((c) => ({
			key: c.key,
			locale: c.locale,
			value: c.newValue,
		}));
		try {
			await apiFetch("/admin/translations", {
				method: "PUT",
				body: JSON.stringify({ changes }),
			});
			setPendingChanges(new Map());
			void refresh();
		} catch (e) {
			alert(e instanceof Error ? e.message : "Failed to save");
		} finally {
			setIsSaving(false);
		}
	}, [data, pendingChanges, pendingCount, refresh]);

	const handleDeleteKey = useCallback(async () => {
		const keyToDelete = deleteConfirmKey;
		if (!keyToDelete) return;
		try {
			await apiFetch(
				`/admin/translations/keys/${encodeURIComponent(keyToDelete)}`,
				{ method: "DELETE" },
			);
			setDeleteConfirmKey(null);
			setPendingChanges((prev) => {
				const next = new Map(prev);
				for (const [id, c] of prev) {
					if (c.key === keyToDelete) next.delete(id);
				}
				return next;
			});
			void refresh();
		} catch (e) {
			alert(e instanceof Error ? e.message : "Failed to delete key");
		}
	}, [deleteConfirmKey, refresh]);

	const handleTranslate = useCallback(
		async (messages: Record<string, string>, targetLocales: string[]) => {
			if (!data) return;
			setIsTranslating(true);
			setTranslationTaskStatus("QUEUED");
			try {
				const res = await apiFetch("/admin/translations/translate", {
					method: "POST",
					body: JSON.stringify({
						sourceLocale: data.sourceLocale,
						targetLocales,
						messages,
					}),
				});
				setTranslationTaskId(res.data.taskId);
			} catch (e) {
				setIsTranslating(false);
				setTranslationTaskId(null);
				setTranslationTaskStatus(null);
				alert(e instanceof Error ? e.message : "Failed to queue translation");
			}
		},
		[data],
	);

	const saveTranslationsFromOutput = useCallback(
		async (output: Record<string, unknown>) => {
			const saved = output?.saved as
				| { translations?: Record<string, Record<string, string>> }
				| undefined;
			const translationsByLocale = saved?.translations;
			if (!translationsByLocale) return;

			const changes: { key: string; locale: string; value: string }[] = [];
			for (const [locale, messages] of Object.entries(translationsByLocale)) {
				for (const [key, value] of Object.entries(messages)) {
					changes.push({ key, locale, value });
				}
			}
			if (changes.length === 0) return;

			try {
				await apiFetch("/admin/translations", {
					method: "PUT",
					body: JSON.stringify({ changes }),
				});
			} catch (e) {
				console.error("Failed to persist translations from task output:", e);
			}
		},
		[],
	);

	useEffect(() => {
		if (!translationTaskId || !isTranslating) return;
		let cancelled = false;
		const poll = async () => {
			if (cancelled) return;
			try {
				const res = await apiFetch(
					`/admin/translations/translate/${translationTaskId}`,
				);
				const status = (res.data?.status ?? "UNKNOWN").toUpperCase();
				setTranslationTaskStatus(status);
				if (TERMINAL_TASK_STATUSES.has(status)) {
					setIsTranslating(false);
					setTranslationTaskId(null);
					if (status === "COMPLETED") {
						if (res.data?.output)
							await saveTranslationsFromOutput(res.data.output);
						void refresh();
					}
				}
			} catch {
				setIsTranslating(false);
				setTranslationTaskId(null);
			}
		};
		void poll();
		const interval = setInterval(() => void poll(), 3000);
		return () => {
			cancelled = true;
			clearInterval(interval);
		};
	}, [isTranslating, refresh, saveTranslationsFromOutput, translationTaskId]);

	const formatKeyDisplay = useCallback((key: string) => {
		if (isPlatformKey(key)) return key.slice(PLATFORM_PREFIX.length);
		return key;
	}, []);

	const tabMissingCount = useCallback(
		(keys: string[]) => {
			if (!data || activeLocale === sourceLocale) return 0;
			const missing = data.analysis.missingKeysByLocale[activeLocale] ?? [];
			const set = new Set(missing);
			return keys.filter((k) => set.has(k)).length;
		},
		[activeLocale, data, sourceLocale],
	);

	if (isLoading) return <p className="p-8">Loading translations...</p>;
	if (error || !data) {
		return (
			<div className="space-y-4 p-8">
				<p className="text-destructive">
					{error || "Failed to load translations."}
				</p>
				<Button onClick={() => void refresh()} variant="soft" size="sm">
					Retry
				</Button>
			</div>
		);
	}

	const marketingMissing = tabMissingCount(marketingKeys);
	const platformMissing = tabMissingCount(platformKeys);

	return (
		<div className="flex h-[calc(100vh-2rem)] flex-col md:h-[calc(100vh-4rem)]">
			<Head title="Admin - Translations" />
			<Tabs
				value={activeTab}
				onValueChange={(v) => setActiveTab(v as "marketing" | "platform")}
				className="flex flex-1 flex-col gap-3 overflow-hidden"
			>
				<div className="flex items-center justify-between">
					<TabsList>
						<TabsTrigger value="marketing">
							Marketing ({marketingKeys.length})
							{marketingMissing > 0 && (
								<Badge
									variant="warning"
									className="ml-1.5 text-orange-600 border-orange-300"
								>
									{marketingMissing}
								</Badge>
							)}
						</TabsTrigger>
						<TabsTrigger value="platform">
							Platform ({platformKeys.length})
							{platformMissing > 0 && (
								<Badge
									variant="warning"
									className="ml-1.5 text-orange-600 border-orange-300"
								>
									{platformMissing}
								</Badge>
							)}
						</TabsTrigger>
					</TabsList>
					<div className="flex items-center gap-2">
						<Select
							value={activeLocale}
							onValueChange={(v) => v && setActiveLocale(v)}
						>
							<SelectTrigger className="w-48">
								<SelectValue />
							</SelectTrigger>
							<SelectContent>
								{locales.map((l) => (
									<SelectItem key={l.code} value={l.code}>
										{l.name} ({l.code})
									</SelectItem>
								))}
							</SelectContent>
						</Select>
						{translationTaskStatus && (
							<Badge variant="outline">Job: {translationTaskStatus}</Badge>
						)}
					</div>
				</div>

				<TabsContent value="marketing" className="mt-0 flex-1 overflow-hidden">
					<MarketingPanel
						collections={marketingCollections}
						activeCollectionId={activeCollectionId}
						setActiveCollectionId={setActiveCollectionId}
						filteredKeys={marketingFilteredKeys}
						activeKey={activeKey}
						setActiveKey={setActiveKey}
						listQuery={listQuery}
						setListQuery={setListQuery}
						activeLocale={activeLocale}
						sourceLocale={sourceLocale}
						activeLocaleMeta={activeLocaleMeta}
						activeEnglishValue={activeEnglishValue}
						activeLocaleValue={activeLocaleValue}
						isActiveMissing={isActiveMissing}
						missingKeys={missingKeys}
						missingInCollection={missingInCollection}
						pendingChanges={pendingChanges}
						getCurrentValue={getCurrentValue}
						handleValueChange={handleValueChange}
						handleTranslate={handleTranslate}
						isTranslating={isTranslating}
						englishChangedMessages={englishChangedMessages}
						englishChangedCount={englishChangedCount}
						isDeleteConfirmOpen={deleteConfirmKey !== null}
						setIsDeleteConfirmOpen={(open: boolean) =>
							setDeleteConfirmKey(open ? (activeKey ?? null) : null)
						}
						handleDeleteKey={handleDeleteKey}
						data={data}
						formatKeyDisplay={formatKeyDisplay}
					/>
				</TabsContent>

				<TabsContent value="platform" className="mt-0 flex-1 overflow-hidden">
					<PlatformPanel
						namespaces={platformNamespaces}
						activeNs={activePlatformNs}
						setActiveNs={(ns) => {
							setActivePlatformNs(ns);
							setActivePlatformChild(null);
						}}
						activeChild={activePlatformChild}
						setActiveChild={setActivePlatformChild}
						filteredKeys={platformFilteredKeys}
						activeKey={activeKey}
						setActiveKey={setActiveKey}
						listQuery={listQuery}
						setListQuery={setListQuery}
						activeLocale={activeLocale}
						sourceLocale={sourceLocale}
						activeLocaleMeta={activeLocaleMeta}
						activeEnglishValue={activeEnglishValue}
						activeLocaleValue={activeLocaleValue}
						isActiveMissing={isActiveMissing}
						missingKeys={missingKeys}
						missingInCollection={missingInCollection}
						pendingChanges={pendingChanges}
						getCurrentValue={getCurrentValue}
						handleValueChange={handleValueChange}
						handleTranslate={handleTranslate}
						isTranslating={isTranslating}
						englishChangedMessages={englishChangedMessages}
						englishChangedCount={englishChangedCount}
						isDeleteConfirmOpen={deleteConfirmKey !== null}
						setIsDeleteConfirmOpen={(open: boolean) =>
							setDeleteConfirmKey(open ? (activeKey ?? null) : null)
						}
						handleDeleteKey={handleDeleteKey}
						data={data}
						formatKeyDisplay={formatKeyDisplay}
					/>
				</TabsContent>
			</Tabs>

			{pendingCount > 0 && (
				<div className="sticky bottom-4 z-20 mt-4">
					<Card>
						<CardContent className="flex flex-wrap items-center justify-between gap-3 py-3">
							<div className="flex items-center gap-2">
								<Badge variant="secondary">{pendingCount}</Badge>
								<p className="text-sm font-medium">Pending changes</p>
							</div>
							<div className="flex gap-2">
								<Button
									variant="solid"
									colorScheme="primary"
									disabled={isSaving}
									onClick={() => void handleSaveChanges()}
									size="sm"
								>
									{isSaving
										? "Saving..."
										: `Save ${pendingCount} ${pendingCount === 1 ? "change" : "changes"}`}
								</Button>
								<Button
									variant="soft"
									onClick={() => setPendingChanges(new Map())}
									size="sm"
								>
									Discard all
								</Button>
							</div>
						</CardContent>
					</Card>
				</div>
			)}
		</div>
	);
}

interface EditorColumnProps {
	activeKey: string;
	activeLocale: string;
	sourceLocale: string;
	activeLocaleMeta: LocaleMeta | null;
	activeEnglishValue: string;
	activeLocaleValue: string;
	isActiveMissing: boolean;
	pendingChanges: Map<string, PendingChange>;
	handleValueChange: (locale: string, key: string, value: string) => void;
	handleTranslate: (
		messages: Record<string, string>,
		targetLocales: string[],
	) => void;
	isTranslating: boolean;
	isDeleteConfirmOpen: boolean;
	setIsDeleteConfirmOpen: (open: boolean) => void;
	handleDeleteKey: () => void;
	data: TranslationsData;
	formatKeyDisplay: (key: string) => string;
}

function EditorColumn({
	activeKey,
	activeLocale,
	sourceLocale,
	activeLocaleMeta,
	activeEnglishValue,
	activeLocaleValue,
	isActiveMissing,
	pendingChanges,
	handleValueChange,
	handleTranslate,
	isTranslating,
	isDeleteConfirmOpen,
	setIsDeleteConfirmOpen,
	handleDeleteKey,
	data,
	formatKeyDisplay,
}: EditorColumnProps) {
	return (
		<div className="flex min-w-0 flex-1 flex-col">
			{activeKey ? (
				<div className="flex flex-1 flex-col gap-4 overflow-y-auto p-4">
					<div className="flex flex-wrap items-center justify-between gap-2">
						<div className="flex flex-wrap items-center gap-2">
							<code className="rounded bg-accent px-2 py-1 text-xs break-all">
								{formatKeyDisplay(activeKey)}
							</code>
							{pendingChanges.has(buildChangeId(activeLocale, activeKey)) && (
								<Badge variant="secondary">Edited</Badge>
							)}
							{isActiveMissing && (
								<Badge
									variant="warning"
									className="text-orange-600 border-orange-300"
								>
									Missing
								</Badge>
							)}
						</div>
						<div className="flex gap-2">
							{activeLocale !== sourceLocale && (
								<Button
									variant="solid"
									colorScheme="primary"
									size="sm"
									disabled={!activeEnglishValue.trim() || isTranslating}
									onClick={() =>
										void handleTranslate({ [activeKey]: activeEnglishValue }, [
											activeLocale,
										])
									}
								>
									{isTranslating ? "Translating..." : "Translate this"}
								</Button>
							)}
							{pendingChanges.has(buildChangeId(activeLocale, activeKey)) && (
								<Button
									size="sm"
									variant="soft"
									onClick={() =>
										handleValueChange(
											activeLocale,
											activeKey,
											data.files[activeLocale]?.[activeKey] ?? "",
										)
									}
								>
									Revert
								</Button>
							)}
							{isDeleteConfirmOpen ? (
								<div className="flex items-center gap-1">
									<Button
										size="sm"
										variant="solid"
										colorScheme="destructive"
										onClick={() => void handleDeleteKey()}
									>
										Confirm Delete
									</Button>
									<Button
										size="sm"
										variant="soft"
										onClick={() => setIsDeleteConfirmOpen(false)}
									>
										Cancel
									</Button>
								</div>
							) : (
								<Button
									size="sm"
									variant="ghost"
									onClick={() => setIsDeleteConfirmOpen(true)}
								>
									Delete
								</Button>
							)}
						</div>
					</div>

					{activeLocale !== sourceLocale && (
						<Card>
							<CardHeader className="py-3">
								<CardTitle className="text-xs text-muted-foreground">
									English
								</CardTitle>
							</CardHeader>
							<CardContent className="py-3">
								<p className="whitespace-pre-wrap break-words text-sm leading-relaxed">
									{activeEnglishValue || (
										<span className="text-muted-foreground">(empty)</span>
									)}
								</p>
							</CardContent>
						</Card>
					)}

					<div className="space-y-2">
						<label htmlFor="translation-editor" className="text-sm font-medium">
							{activeLocaleMeta?.name ?? activeLocale} ({activeLocale})
						</label>
						<Textarea
							id="translation-editor"
							dir={activeLocaleMeta?.isRtl ? "rtl" : "ltr"}
							placeholder="Write translation…"
							value={activeLocaleValue}
							onChange={(e) =>
								handleValueChange(activeLocale, activeKey, e.target.value)
							}
							rows={6}
						/>
					</div>
				</div>
			) : (
				<div className="flex flex-1 items-center justify-center p-8">
					<div className="text-center">
						<p className="text-sm font-medium">Select a string</p>
						<p className="text-xs text-muted-foreground">
							Pick a section, then choose the string to edit.
						</p>
					</div>
				</div>
			)}
		</div>
	);
}

interface KeysColumnProps {
	title: string;
	filteredKeys: string[];
	activeKey: string;
	setActiveKey: (key: string) => void;
	listQuery: string;
	setListQuery: (query: string) => void;
	activeLocale: string;
	sourceLocale: string;
	missingKeys: Set<string>;
	missingInCollection: string[];
	pendingChanges: Map<string, PendingChange>;
	getCurrentValue: (locale: string, key: string) => string;
	handleTranslate: (
		messages: Record<string, string>,
		targetLocales: string[],
	) => void;
	isTranslating: boolean;
	englishChangedMessages: Record<string, string>;
	englishChangedCount: number;
	formatKeyDisplay: (key: string) => string;
}

function KeysColumn({
	title,
	filteredKeys,
	activeKey,
	setActiveKey,
	listQuery,
	setListQuery,
	activeLocale,
	sourceLocale,
	missingKeys,
	missingInCollection,
	pendingChanges,
	getCurrentValue,
	handleTranslate,
	isTranslating,
	englishChangedMessages,
	englishChangedCount,
	formatKeyDisplay,
}: KeysColumnProps) {
	return (
		<div className="flex w-80 shrink-0 flex-col border-r">
			<div className="space-y-2 border-b p-3">
				<div className="flex items-center justify-between">
					<p className="text-sm font-medium">{title}</p>
				</div>
				<Input
					placeholder="Search keys..."
					type="search"
					value={listQuery}
					onChange={(e) => setListQuery(e.target.value)}
				/>
				{activeLocale !== sourceLocale && (
					<div className="flex flex-wrap gap-1.5">
						<Button
							size="sm"
							variant="soft"
							disabled={isTranslating || englishChangedCount === 0}
							onClick={() =>
								void handleTranslate(englishChangedMessages, [activeLocale])
							}
						>
							Translate EN edits ({englishChangedCount})
						</Button>
						<Button
							size="sm"
							variant="soft"
							disabled={isTranslating || missingInCollection.length === 0}
							onClick={() => {
								const msgs: Record<string, string> = {};
								for (const k of missingInCollection) {
									const v = getCurrentValue(sourceLocale, k);
									if (v.trim()) msgs[k] = v;
								}
								if (Object.keys(msgs).length > 0)
									void handleTranslate(msgs, [activeLocale]);
							}}
						>
							Translate missing ({missingInCollection.length})
						</Button>
					</div>
				)}
			</div>
			<div className="flex-1 overflow-y-auto">
				{filteredKeys.map((key) => {
					const isActive = key === activeKey;
					const englishValue = getCurrentValue(sourceLocale, key);
					const localeValue = getCurrentValue(activeLocale, key);
					const isEdited = pendingChanges.has(buildChangeId(activeLocale, key));
					const isMissing =
						activeLocale !== sourceLocale &&
						(missingKeys.has(key) || localeValue.trim().length === 0);

					return (
						<button
							key={key}
							type="button"
							aria-pressed={isActive}
							onClick={() => setActiveKey(key)}
							className={`flex w-full cursor-pointer flex-col items-start gap-1 border-b border-l-[3px] px-4 py-3.5 text-left outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset ${isActive ? "border-l-primary bg-primary/10" : "border-l-transparent hover:bg-accent/60"}`}
						>
							<div className="flex w-full items-start justify-between gap-2">
								<p className="min-w-0 flex-1 break-words text-sm font-medium">
									{englishValue || key}
								</p>
								<div className="flex shrink-0 gap-1">
									{isMissing && (
										<Badge
											variant="warning"
											className="text-orange-600 border-orange-300"
										>
											Missing
										</Badge>
									)}
									{isEdited && <Badge variant="secondary">Edited</Badge>}
								</div>
							</div>
							{activeLocale !== sourceLocale && (
								<p className="break-words text-xs text-muted-foreground">
									{localeValue || (isMissing ? "(missing)" : "(empty)")}
								</p>
							)}
							<code className="text-xs text-muted-foreground">
								{formatKeyDisplay(key)}
							</code>
						</button>
					);
				})}
				{filteredKeys.length === 0 && (
					<p className="p-6 text-center text-sm text-muted-foreground">
						No strings matched.
					</p>
				)}
			</div>
		</div>
	);
}

interface MarketingPanelProps {
	collections: CopyCollection[];
	activeCollectionId: string;
	setActiveCollectionId: (id: string) => void;
	filteredKeys: string[];
	activeKey: string;
	setActiveKey: (key: string) => void;
	listQuery: string;
	setListQuery: (query: string) => void;
	activeLocale: string;
	sourceLocale: string;
	activeLocaleMeta: LocaleMeta | null;
	activeEnglishValue: string;
	activeLocaleValue: string;
	isActiveMissing: boolean;
	missingKeys: Set<string>;
	missingInCollection: string[];
	pendingChanges: Map<string, PendingChange>;
	getCurrentValue: (locale: string, key: string) => string;
	handleValueChange: (locale: string, key: string, value: string) => void;
	handleTranslate: (
		messages: Record<string, string>,
		targetLocales: string[],
	) => void;
	isTranslating: boolean;
	englishChangedMessages: Record<string, string>;
	englishChangedCount: number;
	isDeleteConfirmOpen: boolean;
	setIsDeleteConfirmOpen: (open: boolean) => void;
	handleDeleteKey: () => void;
	data: TranslationsData;
	formatKeyDisplay: (key: string) => string;
}

function MarketingPanel({
	collections,
	activeCollectionId,
	setActiveCollectionId,
	filteredKeys,
	activeKey,
	setActiveKey,
	listQuery,
	setListQuery,
	activeLocale,
	sourceLocale,
	activeLocaleMeta,
	activeEnglishValue,
	activeLocaleValue,
	isActiveMissing,
	missingKeys,
	missingInCollection,
	pendingChanges,
	getCurrentValue,
	handleValueChange,
	handleTranslate,
	isTranslating,
	englishChangedMessages,
	englishChangedCount,
	isDeleteConfirmOpen,
	setIsDeleteConfirmOpen,
	handleDeleteKey,
	data,
	formatKeyDisplay,
}: MarketingPanelProps) {
	return (
		<div className="flex h-full gap-0 overflow-hidden rounded-xl border bg-background">
			<div className="flex w-48 shrink-0 flex-col border-r">
				<div className="border-b p-3">
					<p className="text-sm font-medium">Sections</p>
				</div>
				<div className="flex-1 overflow-y-auto">
					{collections.map((col) => {
						const isActive = col.id === activeCollectionId;
						return (
							<button
								key={col.id}
								type="button"
								aria-pressed={isActive}
								onClick={() => setActiveCollectionId(col.id)}
								className={`flex w-full cursor-pointer items-center justify-between gap-2 border-l-[3px] px-3 py-2 text-left text-sm outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset ${isActive ? "border-l-primary bg-primary/10" : "border-l-transparent hover:bg-accent/60"}`}
							>
								<span className="truncate">{col.label}</span>
								<span className="text-xs text-muted-foreground">
									{col.keys.length}
								</span>
							</button>
						);
					})}
				</div>
			</div>

			<KeysColumn
				title={
					collections.find((c) => c.id === activeCollectionId)?.label ??
					"Strings"
				}
				filteredKeys={filteredKeys}
				activeKey={activeKey}
				setActiveKey={setActiveKey}
				listQuery={listQuery}
				setListQuery={setListQuery}
				activeLocale={activeLocale}
				sourceLocale={sourceLocale}
				missingKeys={missingKeys}
				missingInCollection={missingInCollection}
				pendingChanges={pendingChanges}
				getCurrentValue={getCurrentValue}
				handleTranslate={handleTranslate}
				isTranslating={isTranslating}
				englishChangedMessages={englishChangedMessages}
				englishChangedCount={englishChangedCount}
				formatKeyDisplay={formatKeyDisplay}
			/>

			<EditorColumn
				activeKey={activeKey}
				activeLocale={activeLocale}
				sourceLocale={sourceLocale}
				activeLocaleMeta={activeLocaleMeta}
				activeEnglishValue={activeEnglishValue}
				activeLocaleValue={activeLocaleValue}
				isActiveMissing={isActiveMissing}
				pendingChanges={pendingChanges}
				handleValueChange={handleValueChange}
				handleTranslate={handleTranslate}
				isTranslating={isTranslating}
				isDeleteConfirmOpen={isDeleteConfirmOpen}
				setIsDeleteConfirmOpen={setIsDeleteConfirmOpen}
				handleDeleteKey={handleDeleteKey}
				data={data}
				formatKeyDisplay={formatKeyDisplay}
			/>
		</div>
	);
}

interface PlatformPanelProps {
	namespaces: PlatformNamespace[];
	activeNs: string | null;
	setActiveNs: (ns: string) => void;
	activeChild: string | null;
	setActiveChild: (child: string | null) => void;
	filteredKeys: string[];
	activeKey: string;
	setActiveKey: (key: string) => void;
	listQuery: string;
	setListQuery: (query: string) => void;
	activeLocale: string;
	sourceLocale: string;
	activeLocaleMeta: LocaleMeta | null;
	activeEnglishValue: string;
	activeLocaleValue: string;
	isActiveMissing: boolean;
	missingKeys: Set<string>;
	missingInCollection: string[];
	pendingChanges: Map<string, PendingChange>;
	getCurrentValue: (locale: string, key: string) => string;
	handleValueChange: (locale: string, key: string, value: string) => void;
	handleTranslate: (
		messages: Record<string, string>,
		targetLocales: string[],
	) => void;
	isTranslating: boolean;
	englishChangedMessages: Record<string, string>;
	englishChangedCount: number;
	isDeleteConfirmOpen: boolean;
	setIsDeleteConfirmOpen: (open: boolean) => void;
	handleDeleteKey: () => void;
	data: TranslationsData;
	formatKeyDisplay: (key: string) => string;
}

function PlatformPanel({
	namespaces,
	activeNs,
	setActiveNs,
	activeChild,
	setActiveChild,
	filteredKeys,
	activeKey,
	setActiveKey,
	listQuery,
	setListQuery,
	activeLocale,
	sourceLocale,
	activeLocaleMeta,
	activeEnglishValue,
	activeLocaleValue,
	isActiveMissing,
	missingKeys,
	missingInCollection,
	pendingChanges,
	getCurrentValue,
	handleValueChange,
	handleTranslate,
	isTranslating,
	englishChangedMessages,
	englishChangedCount,
	isDeleteConfirmOpen,
	setIsDeleteConfirmOpen,
	handleDeleteKey,
	data,
	formatKeyDisplay,
}: PlatformPanelProps) {
	const activeNamespace = namespaces.find((ns) => ns.id === activeNs) ?? null;
	const children = activeNamespace?.children ?? [];
	const childTitle = activeChild
		? (children.find((c) => c.id === activeChild)?.label ?? "Keys")
		: (activeNamespace?.label ?? "Keys");

	return (
		<div className="flex h-full gap-0 overflow-hidden rounded-xl border bg-background">
			{/* Column 1: top-level namespaces */}
			<div className="flex w-44 shrink-0 flex-col border-r">
				<div className="border-b p-3">
					<p className="text-sm font-medium">Namespace</p>
				</div>
				<div className="flex-1 overflow-y-auto">
					{namespaces.map((ns) => {
						const isActive = ns.id === activeNs;
						return (
							<button
								key={ns.id}
								type="button"
								aria-pressed={isActive}
								onClick={() => setActiveNs(ns.id)}
								className={`flex w-full cursor-pointer items-center justify-between gap-2 border-l-[3px] px-3 py-2 text-left text-sm outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset ${isActive ? "border-l-primary bg-primary/10" : "border-l-transparent hover:bg-accent/60"}`}
							>
								<span className="truncate">{ns.label}</span>
								<span className="text-xs text-muted-foreground">
									{ns.keys.length}
								</span>
							</button>
						);
					})}
				</div>
			</div>

			{/* Column 2: sub-namespaces within active namespace */}
			{activeNamespace && children.length > 0 && (
				<div className="flex w-44 shrink-0 flex-col border-r">
					<div className="border-b p-3">
						<p className="text-sm font-medium">{activeNamespace.label}</p>
					</div>
					<div className="flex-1 overflow-y-auto">
						<button
							type="button"
							aria-pressed={activeChild === null}
							onClick={() => setActiveChild(null)}
							className={`flex w-full cursor-pointer items-center justify-between gap-2 border-l-[3px] px-3 py-2 text-left text-sm outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset ${activeChild === null ? "border-l-primary bg-primary/10" : "border-l-transparent hover:bg-accent/60"}`}
						>
							<span className="truncate">All</span>
							<span className="text-xs text-muted-foreground">
								{activeNamespace.keys.length}
							</span>
						</button>
						{children.map((child) => {
							const isActive = child.id === activeChild;
							return (
								<button
									key={child.id}
									type="button"
									aria-pressed={isActive}
									onClick={() => setActiveChild(child.id)}
									className={`flex w-full cursor-pointer items-center justify-between gap-2 border-l-[3px] px-3 py-2 text-left text-sm outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset ${isActive ? "border-l-primary bg-primary/10" : "border-l-transparent hover:bg-accent/60"}`}
								>
									<span className="truncate">{child.label}</span>
									<span className="text-xs text-muted-foreground">
										{child.keys.length}
									</span>
								</button>
							);
						})}
					</div>
				</div>
			)}

			<KeysColumn
				title={childTitle}
				filteredKeys={filteredKeys}
				activeKey={activeKey}
				setActiveKey={setActiveKey}
				listQuery={listQuery}
				setListQuery={setListQuery}
				activeLocale={activeLocale}
				sourceLocale={sourceLocale}
				missingKeys={missingKeys}
				missingInCollection={missingInCollection}
				pendingChanges={pendingChanges}
				getCurrentValue={getCurrentValue}
				handleTranslate={handleTranslate}
				isTranslating={isTranslating}
				englishChangedMessages={englishChangedMessages}
				englishChangedCount={englishChangedCount}
				formatKeyDisplay={formatKeyDisplay}
			/>

			<EditorColumn
				activeKey={activeKey}
				activeLocale={activeLocale}
				sourceLocale={sourceLocale}
				activeLocaleMeta={activeLocaleMeta}
				activeEnglishValue={activeEnglishValue}
				activeLocaleValue={activeLocaleValue}
				isActiveMissing={isActiveMissing}
				pendingChanges={pendingChanges}
				handleValueChange={handleValueChange}
				handleTranslate={handleTranslate}
				isTranslating={isTranslating}
				isDeleteConfirmOpen={isDeleteConfirmOpen}
				setIsDeleteConfirmOpen={setIsDeleteConfirmOpen}
				handleDeleteKey={handleDeleteKey}
				data={data}
				formatKeyDisplay={formatKeyDisplay}
			/>
		</div>
	);
}

AdminTranslations.layout = (page: ReactNode) => (
	<AdminLayout>{page}</AdminLayout>
);

export default AdminTranslations;
