import { useMemo } from "react";
import { useAccount, useChainId, useSwitchChain } from "wagmi";
import { defaultChainId, isTestnet } from "@/lib/wagmi/wagmi.config";

interface UseNetworkCheckResult {
	isWrongNetwork: boolean;
	chainId: number;
	expectedChainName: string;
	switchToCorrectNetwork: () => void;
	isSwitching: boolean;
	switchError: unknown;
}

/**
 * Hook to check network status and provide switch functionality
 */
export function useNetworkCheck(): UseNetworkCheckResult {
	const { isConnected } = useAccount();
	const chainId = useChainId();
	const {
		switchChain,
		isPending: isSwitching,
		error: switchError,
	} = useSwitchChain();

	const isWrongNetwork = useMemo(() => {
		if (!isConnected) return false;

		if (isTestnet) {
			return chainId !== 31337 && chainId !== 11155111;
		}

		return chainId !== 1;
	}, [isConnected, chainId]);

	const expectedChainName = useMemo(() => {
		if (isTestnet) {
			return "Anvil Local or Sepolia";
		}
		return "Ethereum Mainnet";
	}, []);

	// Switch to the correct network
	const switchToCorrectNetwork = () => {
		switchChain({ chainId: defaultChainId });
	};

	return {
		/** Whether connected to wrong network */
		isWrongNetwork,
		/** Current chain ID */
		chainId,
		/** Expected chain name for display */
		expectedChainName,
		/** Switch to correct network */
		switchToCorrectNetwork,
		/** Whether switch is in progress */
		isSwitching,
		/** Error from switch attempt */
		switchError,
	};
}
