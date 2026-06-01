{ pkgs, ... }:

{
  languages.ruby = {
    enable = true;
    version = "3.4.5";
    bundler.enable = true;
  };

  languages.javascript = {
    enable = true;
    bun.enable = true;
    npm.enable = true;
  };

  packages = with pkgs; [
    watchexec
    foundry
    libyaml
    openssl
  ];

  services.postgres = {
    enable = true;
    listen_addresses = "127.0.0.1";
    initialDatabases = [
      { name = "postgres"; }
      { name = "ern_development"; }
    ];
  };

  dotenv.enable = true;

  env = {
    DATABASE_URL = "postgresql://localhost/ern_development";

    # Anvil contract addresses (deterministic — redeployed by the contracts watcher)
    VITE_ERN_USDC_ADDRESS = "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1";
    VITE_ERN_USDT_ADDRESS = "0x322813Fd9A801c5507c9de605d63CEA4f2CE6c44";
    VITE_USDC_ADDRESS = "0x5FbDB2315678afecb367f032d93F642f64180aa3";
    VITE_USDT_ADDRESS = "0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512";
    VITE_WBTC_ADDRESS = "0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0";
    VITE_REWARDS_DISTRIBUTOR_ADDRESS = "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f";
    VITE_ETH_RPC_URL = "http://localhost:8545";
    VITE_WALLET_CONNECT_PROJECT_ID = "local";
  };

  tasks."platform:setup" = {
    exec = ''
      cd apps/platform
      bun install
      bundle install
      echo "Waiting for postgres..."
      until pg_isready -q -d postgres; do sleep 0.5; done
      echo "Running db:prepare..."
      bin/rails db:prepare
      echo "Setup complete."
    '';
    before = [
      "devenv:processes:platform"
    ];
  };

  processes = {
    anvil.exec = "anvil";
    contracts = {
      exec = "bash script/watch.sh";
      cwd = "./apps/platform/contracts/v1";
    };
    platform = {
      exec = "bin/dev";
      cwd = "./apps/platform";
    };
  };
}
