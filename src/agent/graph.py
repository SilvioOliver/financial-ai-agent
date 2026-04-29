"""
Financial AI Agent — versão otimizada (inteligente)
"""

from typing import TypedDict, Annotated, List
import operator
import numpy as np
import re

from langchain_openai import ChatOpenAI
from langchain_core.messages import HumanMessage, ToolMessage
from langchain_core.tools import tool
from langgraph.graph import StateGraph, END

import yfinance as yf

# 🔥 CONTROLE
USE_REAL_LLM = False


# ── STATE ──────────────────────────────────────────────────────────────────────

class AgentState(TypedDict):
    messages: Annotated[List, operator.add]
    question: str
    iteration: int


# ── UTIL ───────────────────────────────────────────────────────────────────────

def extract_ticker(question: str) -> str:
    tickers = ["PETR4", "VALE3", "ITUB4", "BBDC4"]
    match = re.search(rf"({'|'.join(tickers)})", question.upper())
    return match.group(1) + ".SA" if match else "PETR4.SA"


# ── TOOL ───────────────────────────────────────────────────────────────────────

@tool
def analyze_asset(ticker: str, period: str = "1y") -> str:
    """
    Analisa um ativo comparando com o Ibovespa.
    Retorna retorno, volatilidade e Sharpe.
    """
    try:
        tickers = [ticker, "^BVSP"]
        data = yf.download(tickers, period=period, progress=False)["Close"]

        if data.empty:
            return "Sem dados"

        results = {}

        for col in data.columns:
            series = data[col].dropna()

            if len(series) < 2:
                continue

            returns = series.pct_change().dropna()

            retorno = (1 + returns).prod() - 1
            vol = returns.std() * np.sqrt(252)
            sharpe = (retorno - 0.1075) / vol

            results[col] = {
                "retorno": float(retorno * 100),
                "vol": float(vol * 100),
                "sharpe": float(sharpe),
            }

        asset = ticker
        ibov = "^BVSP"

        if asset not in results or ibov not in results:
            return "Erro ao calcular métricas"

        outperform = results[asset]["retorno"] - results[ibov]["retorno"]

        return (
            f"{asset} vs IBOV ({period})\n\n"
            f"{asset}:\n"
            f"  Retorno: {results[asset]['retorno']:.2f}%\n"
            f"  Volatilidade: {results[asset]['vol']:.2f}%\n"
            f"  Sharpe: {results[asset]['sharpe']:.2f}\n\n"
            f"IBOV:\n"
            f"  Retorno: {results[ibov]['retorno']:.2f}%\n\n"
            f"Outperformance: {outperform:.2f} pp"
        )

    except Exception as e:
        return f"Erro: {str(e)}"


# 🔥 TOOLS
TOOLS = [analyze_asset]
TOOLS_MAP = {t.name: t for t in TOOLS}


# ── LLM ────────────────────────────────────────────────────────────────────────

if USE_REAL_LLM:
    llm = ChatOpenAI(model="gpt-4o-mini", temperature=0)
    llm_with_tools = llm.bind_tools(TOOLS)


# ── NODES ──────────────────────────────────────────────────────────────────────

def planner_node(state: AgentState) -> AgentState:

    if not USE_REAL_LLM:
        last = state["messages"][-1]

        # resposta final
        if isinstance(last, ToolMessage):
            class Final:
                def __init__(self, content):
                    self.content = content

            return {"messages": [Final(f"Resultado:\n{last.content}")],
                    "iteration": state["iteration"] + 1}

        # extrai ticker dinamicamente
        ticker = extract_ticker(state["question"])

        class Fake:
            def __init__(self):
                self.tool_calls = [{
                    "name": "analyze_asset",
                    "args": {"ticker": ticker, "period": "1y"},
                    "id": "1"
                }]
                self.content = ""

        return {"messages": [Fake()], "iteration": state["iteration"] + 1}

    # modo real
    response = llm_with_tools.invoke(state["messages"])
    return {"messages": [response], "iteration": state["iteration"] + 1}


def executor_node(state: AgentState) -> AgentState:
    last = state["messages"][-1]
    outputs = []

    if hasattr(last, "tool_calls"):
        for call in last.tool_calls:
            result = TOOLS_MAP[call["name"]].invoke(call["args"])

            outputs.append(
                ToolMessage(content=str(result), tool_call_id=call["id"])
            )

    return {"messages": outputs}


def should_continue(state: AgentState):
    last = state["messages"][-1]

    if state["iteration"] >= 3:
        return "end"

    if not hasattr(last, "tool_calls"):
        return "end"

    return "continue"


# ── GRAPH ──────────────────────────────────────────────────────────────────────

def build_graph():
    g = StateGraph(AgentState)

    g.add_node("planner", planner_node)
    g.add_node("executor", executor_node)

    g.set_entry_point("planner")

    g.add_conditional_edges(
        "planner",
        should_continue,
        {"continue": "executor", "end": END},
    )

    g.add_edge("executor", "planner")

    return g.compile()


# ── AGENT ──────────────────────────────────────────────────────────────────────

class FinancialAgent:
    def __init__(self):
        self.graph = build_graph()

    def run(self, question: str):
        state = {
            "messages": [HumanMessage(content=question)],
            "question": question,
            "iteration": 0,
        }

        result = self.graph.invoke(state)
        last = result["messages"][-1]

        return getattr(last, "content", str(last))


# ── TESTE ──────────────────────────────────────────────────────────────────────

if __name__ == "__main__":
    agent = FinancialAgent()

    print("\nTESTANDO AGENTE...\n")

    print(agent.run("Qual o retorno da PETR4?"))
    print()
    print(agent.run("Compare VALE3 com o mercado"))