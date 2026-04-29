# Financial AI Agent

Agente inteligente para análise financeira que combina **SQL avançado + dados de mercado + IA**, permitindo responder perguntas de negócio de forma automatizada.

---

## 🚀 O que este projeto faz

Este agente é capaz de:

- 📊 Analisar ativos financeiros (ex: PETR4, VALE3)
- 📈 Comparar performance vs benchmark (Ibovespa)
- 📉 Calcular métricas como:
  - Retorno acumulado
  - Volatilidade
  - Sharpe Ratio
- 🧠 Interpretar perguntas e tomar decisões automaticamente
- 🗄️ Executar queries SQL para análises de negócio:
  - Rentabilidade por unidade
  - Segmentação de clientes (RFM)
  - Crescimento MoM

---

## 🧠 Exemplo de uso

Pergunta:

Qual o retorno da PETR4?

Resposta:

PETR4.SA vs IBOV (1y)

PETR4:
  Retorno: 76.53%
  Volatilidade: 24.67%
  Sharpe: 2.10

IBOV:
  Retorno: 18.20%

Outperformance: +58.33 pp

---

## 🏗️ Arquitetura

Planner → Executor → Loop de decisão

- Planner: decide qual ação tomar  
- Executor: executa tools (market data, SQL)  
- Loop: refina até chegar na resposta final  

---

## 🗄️ Análises em SQL

- Retorno acumulado
- Volatilidade
- Sharpe Ratio
- Segmentação RFM
- Crescimento MoM
- Ranking de performance

---

## 🧰 Tecnologias utilizadas

- Python
- LangGraph
- LangChain
- DuckDB
- yFinance
- SQL

---

## ▶️ Como executar

pip install -r requirements.txt  
python src/agent/graph.py

---

## 🔑 Configuração (opcional)

export OPENAI_API_KEY=your_key_here

---

## 🎯 Objetivo

Demonstrar habilidades em IA, análise financeira e engenharia de dados.
