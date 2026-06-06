#!/bin/bash

# 1. Verifica se o usuário informou o domínio como argumento
if [ $# -eq 0 ]
then
    echo -e "You need to specify the target domain.\n"
    echo -e "Usage:"
    echo -e "\t$0 <domain>"
    exit 1
else
    domain=$1
fi

# Variáveis globais para armazenar os dados descobertos
cidr_ips=""

# 2. Função para identificar a faixa de rede (NetRange/CIDR)
function network_range {
    for ip in $ipaddr
    do
        echo -e "\n[+] Buscando NetRange para $ip..."
        netrange=$(whois $ip | grep -i "NetRange\|CIDR" | tee -a CIDR.txt)
        cidr=$(whois $ip | grep -i "CIDR" | awk '{print $2}' | head -n 1)
        
        if [ ! -z "$cidr" ]; then
            # O comando 'prips' transforma o CIDR (ex: 192.168.1.0/24) em uma lista de IPs únicos
            cidr_ips=$(prips $cidr)
            echo -e "NetRange encontrado:\n$netrange"
        else
            echo -e "[-] Nenhum bloco CIDR encontrado via WHOIS para $ip."
        fi
    done
}

# 3. Função para testar ping nos hosts descobertos
function ping_host {
    # Se a variável estiver vazia porque o usuário pulou a opção 1, força a descoberta do CIDR antes
    if [ -z "$cidr_ips" ]; then
        network_range
    fi

    if [ -z "$cidr_ips" ]; then
        echo "[-] Impossível realizar o ping: Nenhuma faixa de IPs disponível."
        return
    fi

    hosts_up=0
    hosts_total=0
    
    echo -e "\nPinging host(s):"
    for host in $cidr_ips
    do
        # Envia 2 pings rápidos esperando no máximo 1 segundo (-W 1) para não travar o script
        ping -c 2 -W 1 $host > /dev/null 2>&1
        if [ $? -eq 0 ]
        then
            echo "[+] $host is up."
            ((hosts_up++))
        else
            echo "[-] $host is down."
        fi
        ((hosts_total++))
    done
    
    echo -e "\n📊 Resumo: $hosts_up de $hosts_total hosts estão ativos."
}

# 4. Resolve o domínio para IP utilizando consultas DNS nativas
echo -e "[*] Identificando o endereço IP do domínio: $domain..."
hosts=$(host $domain | grep "has address" | cut -d" " -f4 | tee discovered_hosts.txt)

if [ -z "$hosts" ]; then
    echo "[-] Não foi possível resolver o domínio $domain. Verifique a conexão ou o nome."
    exit 1
fi

echo -e "Discovered IP address:\n$hosts\n"
ipaddr=$(echo "$hosts" | tr "\n" " ")

# 5. Menu interativo de opções
echo -e "Additional options available:"
echo -e "\t1) Identify the corresponding network range of target domain."
echo -e "\t2) Ping discovered hosts."
echo -e "\t3) All checks."
echo -e "\t*) Exit.\n"

read -p "Select your option: " opt

# O asterisco de saída do case NUNCA deve usar aspas
case $opt in
    1) network_range ;;
    2) ping_host ;;
    3) network_range && ping_host ;;
    *) echo "Saindo..."; exit 0 ;;
esac
