#!/bin/bash

SCRIPT_DIR="(cd"(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=funcoes.sh
source "${SCRIPT_DIR}/funcoes.sh"

readonly TITULO="Diagnóstico de Rede - IFPB"

exibir_janela_resultado() {
  local subtitulo="$1"
  local conteudo="$2"

  echo "${conteudo}" | yad --text-info \
    --title="${TITULO} - ${subtitulo}" \
    --width=650 \
    --height=400 \
    --fontname="Monospace 10" \
    --button="Fechar:0"
}

acao_dns() {
  local dominio
  local resultado

  dominio=$(yad --entry \
    --title="${TITULO} - DNS" \
    --text="Informe o domínio para teste de resolução DNS:" \
    --entry-text="ifpb.edu.br" \
    --width=400)

  if [[ $? -ne 0 ]]; then
    return
  fi

  resultado=(diagnosticodns"{dominio}")
  exibir_janela_resultado "Diagnóstico DNS" "${resultado}"
}

acao_conectividade() {
  local destino
  local resultado

  destino=$(yad --entry \
    --title="${TITULO} - Conectividade" \
    --text="Informe um IPv4 ou domínio externo para ping:" \
    --entry-text="8.8.8.8" \
    --width=400)

  if [[ $? -ne 0 ]]; then
    return
  fi

  resultado=(testarconectividade"{destino}")
  exibir_janela_resultado "Teste de Conectividade" "${resultado}"
}

acao_relatorio() {
  local entrada
  local dominio
  local destino
  local resultado

  entrada=$(yad --form \
    --title="${TITULO} - Gerar Relatório" \
    --text="Parâmetros para os testes do relatório:" \
    --field="Domínio para DNS:" "ifpb.edu.br" \
    --field="Destino externo (Ping):" "8.8.8.8" \
    --width=420)

  if [[ $? -ne 0 ]]; then
    return
  fi

  dominio=(echo"{entrada}" | awk -F'|' '{print $1}')
  destino=(echo"{entrada}" | awk -F'|' '{print $2}')

  resultado=(gerarrelatorio"{dominio}" "${destino}")
  exibir_janela_resultado "Geração de Relatório" "${resultado}"
}

main() {
  local escolha
  local opcao
  local resultado

  if ! verificar_dependencias; then
    exit 1
  fi

  while true; do
    escolha=$(yad --list \
      --title="${TITULO}" \
      --text="Selecione uma opção de diagnóstico abaixo:" \
      --width=550 \
      --height=360 \
      --column="ID" --column="Funcionalidade" \
      "1" "Identificar Interfaces de Rede" \
      "2" "Diagnóstico de Endereçamento IP" \
      "3" "Diagnóstico de Roteamento (Gateway)" \
      "4" "Diagnóstico de DNS" \
      "5" "Teste de Conectividade (Ping)" \
      "6" "Gerar Relatório Completo (.txt)" \
      "0" "Sair" \
      --button="Executar:0" \
      --button="Sair:1")

    if [[ $? -ne 0 ]]; then
      break
    fi

    opcao=(echo"{escolha}" | awk -F'|' '{print $1}')

    case "${opcao}" in
      1)
        resultado=$(obter_interfaces)
        exibir_janela_resultado "Interfaces de Rede" "${resultado}"
        ;;
      2)
        resultado=$(obter_enderecamento_ip)
        exibir_janela_resultado "Endereçamento IP" "${resultado}"
        ;;
      3)
        resultado=$(obter_roteamento)
        exibir_janela_resultado "Tabela de Roteamento" "${resultado}"
        ;;
      4)
        acao_dns
        ;;
      5)
        acao_conectividade
        ;;
      6)
        acao_relatorio
        ;;
      0)
        break
        ;;
      *)
        yad --error --title="${TITULO}" --text="Selecione uma opção válida na lista."
        ;;
    esac
  done
}

main "$@"
