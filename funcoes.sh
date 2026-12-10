#!/bin/bash

readonly LOG_DIR="./relatorios"

verificar_dependencias() {
  local ferramentas=("yad" "ip" "ping" "getent" "grep" "awk")
  local faltando=()
  local cmd

  for cmd in "${ferramentas[@]}"; do
    if ! command -v "${cmd}" >/dev/null 2>&1; then
      faltando+=("${cmd}")
    fi
  done

  if [[ ${#faltando[@]} -gt 0 ]]; then
    echo "ERRO: As seguintes ferramentas não foram encontradas: ${faltando[*]}" >&2
    echo "Instale-as antes de continuar (ex: sudo apt install yad iproute2 iputils-ping)." >&2
    return 1
  fi

  return 0
}

validar_ipv4() {
  local ip="$1"
  local octeto='(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])'
  local regex="^${octeto}\.${octeto}\.${octeto}\.${octeto}$"

  if [[ "${ip}" =~ ${regex} ]]; then
    return 0
  fi
  return 1
}

validar_dominio() {
  local dominio="$1"
  local regex='^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$'

  if [[ "${dominio}" =~ ${regex} ]]; then
    return 0
  fi
  return 1
}

obter_interfaces() {
  local saida
  saida=$(ip -brief link show | grep -v "^lo")

  if [[ -z "${saida}" ]]; then
    echo "ERRO: Nenhuma interface de rede física ou virtual encontrada."
    return 1
  fi

  echo "=== INTERFACES DE REDE DISPONÍVEIS ==="
  echo "${saida}"
  return 0
}

obter_enderecamento_ip() {
  local saida
  saida=$(ip -brief -4 addr show)

  if [[ -z "${saida}" ]]; then
    echo "ERRO: Nenhum endereço IPv4 configurado nas interfaces."
    return 1
  fi

  echo "=== ENDEREÇAMENTO IPv4 POR INTERFACE ==="
  echo "${saida}"
  return 0
}

obter_roteamento() {
  local tabela
  local gateway

  tabela=$(ip route show)
  gateway=$(ip route show default | awk '{print $3}' | head -n 1)

  echo "=== TABELA DE ROTEAMENTO ==="
  if [[ -z "${tabela}" ]]; then
    echo "ERRO: Tabela de roteamento vazia."
    return 1
  fi
  echo "${tabela}"
  echo ""

  if [[ -z "${gateway}" ]]; then
    echo "AVISO/ERRO: Nenhuma rota padrão (default gateway) configurada!"
    return 1
  fi

  echo "Gateway Padrão Identificado: ${gateway}"
  return 0
}

diagnostico_dns() {
  local dominio_teste="${1:-ifpb.edu.br}"
  local servidores
  local resolucao

  if ! validar_dominio "${dominio_teste}"; then
    echo "ERRO: O domínio '${dominio_teste}' possui formato inválido."
    return 1
  fi

  echo "=== SERVIDORES DNS CONFIGURADOS (/etc/resolv.conf) ==="
  if [[ -r "/etc/resolv.conf" ]]; then
    servidores=$(grep "^nameserver" /etc/resolv.conf)
    if [[ -z "${servidores}" ]]; then
      echo "AVISO: Nenhum servidor 'nameserver' encontrado em /etc/resolv.conf."
    else
      echo "${servidores}"
    fi
  else
    echo "ERRO: Não foi possível ler o arquivo /etc/resolv.conf."
    return 1
  fi

  echo ""
  echo "=== TESTE DE RESOLUÇÃO DNS (${dominio_teste}) ==="
  resolucao=(getentahosts"{dominio_teste}" | awk '{print $1}' | head -n 1)

  if [[ -z "${resolucao}" ]]; then
    echo "ERRO: Falha na resolução DNS para o domínio '${dominio_teste}'."
    return 1
  fi

  echo "Sucesso! '${dominio_teste}' resolvido para o IP: ${resolucao}"
  return 0
}

testar_conectividade() {
  local destino_externo="${1:-8.8.8.8}"
  local gateway
  local status_geral=0

  if ! validar_ipv4 "destinoexterno"&&!validardominio"{destino_externo}"; then
    echo "ERRO: Destino '${destino_externo}' inválido. Informe um IPv4 ou domínio válido."
    return 1
  fi

  echo "=-= TESTE DE CONECTIVIDADE =-="

  gateway=$(ip route show default | awk '{print $3}' | head -n 1)
  if [[ -z "${gateway}" ]]; then
    echo "[Gateway] ERRO: Não há rota padrão configurada para testar."
    status_geral=1
  else
    if ping -c 2 -W 2 "${gateway}" >/dev/null 2>&1; then
      echo "[Gateway] OK: Gateway (${gateway}) respondeu ao ping."
    else
      echo "[Gateway] ERRO: Falha ao pingar o gateway (${gateway})."
      status_geral=1
    fi
  fi

  if ping -c 2 -W 3 "${destino_externo}" >/dev/null 2>&1; then
    echo "[Externo] OK: Destino (${destino_externo}) acessível."
  else
    echo "[Externo] ERRO: Sem resposta do destino externo (${destino_externo})."
    status_geral=1
  fi

  return "${status_geral}"
}

gerar_relatorio() {
  local dominio_dns="${1:-ifpb.edu.br}"
  local destino_ping="${2:-8.8.8.8}"
  local data_hora
  local nome_arquivo

  data_hora=$(date "+%Y-%m-%d_%H-%M-%S")
  nome_arquivo="${LOG_DIR}/relatorio_rede_${data_hora}.txt"

  if ! mkdir -p "${LOG_DIR}" 2>/dev/null; then
    echo "ERRO: Não foi possível criar o diretório '${LOG_DIR}'."
    return 1
  fi

  if ! touch "${nome_arquivo}" 2>/dev/null; then
    echo "ERRO: Sem permissão para gravar o arquivo '${nome_arquivo}'."
    return 1
  fi

  {
    echo ""=-=-=-=-==-=-=-=-=-=-=-=-==-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-="
    echo " RELATÓRIO DE DIAGNÓSTICO DE REDE - IFPB / CSTRC"
    echo " Data/Hora: $(date '+%d/%m/%Y às %H:%M:%S')"
    echo " Hostname:  $(hostname)"
    echo "=-=-=-=-==-=-=-=-=-=-=-=-==-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-="
    echo ""
    obter_interfaces
    echo ""
    obter_enderecamento_ip
    echo ""
    obter_roteamento
    echo ""
    diagnostico_dns "${dominio_dns}"
    echo ""
    testar_conectividade "${destino_ping}"
    echo ""
    echo "=-=-=-=-==-=-=-=-=-=-=-=-==-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-="
    echo " FIM DO RELATÓRIO"
    echo "=-=-=-=-==-=-=-=-=-=-=-=-==-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-="
  } >"${nome_arquivo}"

  echo "Relatório salvo com sucesso em:"
  echo "${nome_arquivo}"
  return 0
}
