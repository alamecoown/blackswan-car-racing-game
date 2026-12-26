// Blackswan Car Racing - Web3 Crypto Virtual Coin Store (Unlocks after Level 10)
(function (global) {
  'use strict';

  const CHAINS = {
    bnb: {
      id: 'bnb',
      name: 'BNB Smart Chain (BEP-20)',
      symbol: 'BNB / USDT',
      address: '0x900d261C2b95b61Af94f891E173fb47bf606Fd77',
      chainIdHex: '0x38',
      rpcUrl: 'https://bsc-dataseed.binance.org/',
      explorer: 'https://bscscan.com/tx/'
    },
    solana: {
      id: 'solana',
      name: 'Solana Network',
      symbol: 'SOL / USDC',
      address: '8tqAbCjKCuWBvrJKb4Qqh2ob88LnX39dbyQoREPQYRVZ',
      rpcUrl: 'https://api.mainnet-beta.solana.com',
      explorer: 'https://solscan.io/tx/'
    },
    tron: {
      id: 'tron',
      name: 'Tron Network (TRC-20)',
      symbol: 'TRX / USDT',
      address: 'TRidoPZyFPumC8gGweL2k6YN1C2zz2Ufan',
      apiUrl: 'https://api.trongrid.io/wallet/gettransactionbyid',
      explorer: 'https://tronscan.org/#/transaction/'
    },
    ethereum: {
      id: 'ethereum',
      name: 'Ethereum Mainnet (ERC-20)',
      symbol: 'ETH / USDT',
      address: '0x900d261C2b95b61Af94f891E173fb47bf606Fd77',
      chainIdHex: '0x1',
      rpcUrl: 'https://ethereum-rpc.publicnode.com',
      explorer: 'https://etherscan.io/tx/'
    }
  };

  // Exact conversion: $2 USD = 4,000 Virtual Dollars => $1 USD = 2,000 Virtual Dollars
  const VIRTUAL_PER_USD = 2000;

  function usdToVirtual(usdAmount) {
    const num = Number(usdAmount);
    if (!Number.isFinite(num) || num <= 0) return 0;
    return Math.floor(num * VIRTUAL_PER_USD);
  }

  class Web3Store {
    constructor() {
      this.connectedWallet = null; // { providerName, address }
    }

    async connectWallet(walletType) {
      // walletType: 'trust' | 'metamask' | 'phantom'
      try {
        if (walletType === 'phantom') {
          if (window.solana && window.solana.isPhantom) {
            const resp = await window.solana.connect();
            this.connectedWallet = { providerName: 'Phantom', address: resp.publicKey.toString() };
            return { ok: true, wallet: this.connectedWallet };
          }
          this.openDeepLink('phantom://browse/https://www.blackswanofficial.xyz');
          this.connectedWallet = { providerName: 'Phantom (Mobile Deep-Link)', address: 'Ready for On-Chain Deposit' };
          return { ok: true, wallet: this.connectedWallet, deepLinked: true };
        }

        if (walletType === 'metamask') {
          if (window.ethereum && window.ethereum.isMetaMask) {
            const accounts = await window.ethereum.request({ method: 'eth_requestAccounts' });
            this.connectedWallet = { providerName: 'MetaMask', address: accounts[0] };
            return { ok: true, wallet: this.connectedWallet };
          }
          this.openDeepLink('metamask://dapp/www.blackswanofficial.xyz');
          this.connectedWallet = { providerName: 'MetaMask (Mobile Deep-Link)', address: 'Ready for On-Chain Deposit' };
          return { ok: true, wallet: this.connectedWallet, deepLinked: true };
        }

        if (walletType === 'trust') {
          if (window.ethereum && (window.ethereum.isTrust || window.ethereum.isTrustWallet)) {
            const accounts = await window.ethereum.request({ method: 'eth_requestAccounts' });
            this.connectedWallet = { providerName: 'Trust Wallet', address: accounts[0] };
            return { ok: true, wallet: this.connectedWallet };
          }
          this.openDeepLink('trust://open_url?coin_id=20000714&url=https://www.blackswanofficial.xyz');
          this.connectedWallet = { providerName: 'Trust Wallet (Mobile Deep-Link)', address: 'Ready for On-Chain Deposit' };
          return { ok: true, wallet: this.connectedWallet, deepLinked: true };
        }

        return { ok: false, error: 'Unsupported wallet type.' };
      } catch (err) {
        return { ok: false, error: err && err.message ? err.message : 'Wallet connection canceled.' };
      }
    }

    openDeepLink(url) {
      if (window.AndroidBridge && window.AndroidBridge.openExternalUrl) {
        window.AndroidBridge.openExternalUrl(url);
      } else {
        window.open(url, '_blank');
      }
    }

    /**
     * Verifies an on-chain transaction hash against public RPC/explorer endpoints
     * to confirm recipient matches Blackswan deposit address and tx succeeded.
     */
    async verifyOnChainTx(chainId, txHash, usdAmount, claimedTxList) {
      const cleanHash = String(txHash || '').trim();
      const usd = Number(usdAmount);
      const chain = CHAINS[chainId];

      if (!chain) return { ok: false, error: 'Invalid blockchain selected.' };
      if (!Number.isFinite(usd) || usd < 2) {
        return { ok: false, error: 'Minimum deposit is $2 USD (4,000 Virtual Dollars).' };
      }
      if (cleanHash.length < 20) {
        return { ok: false, error: 'Please paste a valid on-chain transaction hash / signature.' };
      }
      const normKey = chainId + ':' + cleanHash.toLowerCase();
      if (Array.isArray(claimedTxList) && claimedTxList.includes(normKey)) {
        return { ok: false, error: 'This transaction hash has already been credited to your profile.' };
      }

      try {
        if (chainId === 'bnb' || chainId === 'ethereum') {
          if (!/^0x[a-fA-F0-9]{64}$/.test(cleanHash)) {
            return { ok: false, error: 'Invalid EVM transaction hash format (expected 0x + 64 hex chars).' };
          }
          const [txRes, rcptRes] = await Promise.all([
            fetch(chain.rpcUrl, {
              method: 'POST',
              headers: { 'Content-Type': 'application/json' },
              body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'eth_getTransactionByHash', params: [cleanHash] })
            }).then(r => r.json()),
            fetch(chain.rpcUrl, {
              method: 'POST',
              headers: { 'Content-Type': 'application/json' },
              body: JSON.stringify({ jsonrpc: '2.0', id: 2, method: 'eth_getTransactionReceipt', params: [cleanHash] })
            }).then(r => r.json())
          ]);
          const tx = txRes && txRes.result;
          const rcpt = rcptRes && rcptRes.result;
          if (!tx || !rcpt) {
            return { ok: false, error: 'Transaction not found or still pending on ' + chain.name + '.' };
          }
          if (rcpt.status !== '0x1') {
            return { ok: false, error: 'On-chain transaction failed (reverted).' };
          }
          const targetAddr = chain.address.toLowerCase();
          const targetClean = targetAddr.replace('0x', '');
          const directTo = (tx.to || '').toLowerCase() === targetAddr;
          const inputHasRecipient = (tx.input || '').toLowerCase().includes(targetClean);
          if (!directTo && !inputHasRecipient) {
            return { ok: false, error: 'Transaction recipient does not match Blackswan ' + chain.name + ' deposit address.' };
          }
          return { ok: true, normKey, virtualCredit: usdToVirtual(usd), usd, chainName: chain.name };
        }

        if (chainId === 'solana') {
          const res = await fetch(chain.rpcUrl, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              jsonrpc: '2.0',
              id: 1,
              method: 'getTransaction',
              params: [cleanHash, { encoding: 'jsonParsed', maxSupportedTransactionVersion: 0 }]
            })
          }).then(r => r.json());
          const tx = res && res.result;
          if (!tx) {
            return { ok: false, error: 'Solana transaction not found or still confirming.' };
          }
          if (tx.meta && tx.meta.err) {
            return { ok: false, error: 'Solana transaction failed on-chain.' };
          }
          const rawStr = JSON.stringify(tx);
          if (!rawStr.includes(chain.address)) {
            return { ok: false, error: 'Transaction does not involve Blackswan Solana deposit address.' };
          }
          return { ok: true, normKey, virtualCredit: usdToVirtual(usd), usd, chainName: chain.name };
        }

        if (chainId === 'tron') {
          const res = await fetch(chain.apiUrl, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ value: cleanHash, visible: true })
          }).then(r => r.json());
          if (!res || !res.txID) {
            return { ok: false, error: 'Tron transaction not found or still pending.' };
          }
          const ret = res.ret && res.ret[0] && res.ret[0].contractRet;
          if (ret && ret !== 'SUCCESS') {
            return { ok: false, error: 'Tron transaction did not succeed (' + ret + ').' };
          }
          const rawStr = JSON.stringify(res);
          if (!rawStr.includes(chain.address)) {
            return { ok: false, error: 'Tron transaction does not match Blackswan Tron deposit address.' };
          }
          return { ok: true, normKey, virtualCredit: usdToVirtual(usd), usd, chainName: chain.name };
        }

        return { ok: false, error: 'Unsupported chain.' };
      } catch (err) {
        return {
          ok: false,
          error: 'Could not reach ' + chain.name + ' RPC right now. Check internet connection and retry.'
        };
      }
    }
  }

  global.BS_CHAINS = CHAINS;
  global.BS_usdToVirtual = usdToVirtual;
  global.BS_Web3Store = new Web3Store();
})(window);
