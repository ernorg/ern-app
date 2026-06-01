"use client";

import { createContext, type ReactNode, useContext, useState } from "react";

interface Wallet {
	id: number;
	address: string;
	referral_code: string;
}

interface WalletContextType {
	wallet: Wallet | null;
	setWallet: (wallet: Wallet | null) => void;
}

const WalletContext = createContext<WalletContextType | undefined>(undefined);

export function WalletProvider({ children }: { children: ReactNode }) {
	const [wallet, setWallet] = useState<Wallet | null>(null);

	return (
		<WalletContext.Provider value={{ wallet, setWallet }}>
			{children}
		</WalletContext.Provider>
	);
}

export function useWallet() {
	const context = useContext(WalletContext);
	if (context === undefined) {
		throw new Error("useWallet must be used within a WalletProvider");
	}
	return context;
}
