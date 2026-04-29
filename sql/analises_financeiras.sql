-- =============================================================
-- 01_portfolio_analysis.sql
-- Análise de portfólio com window functions
-- =============================================================

-- Retorno acumulado por ativo com benchmark
WITH daily_returns AS (
    SELECT
        ativo,
        date,
        preco,
        LAG(preco) OVER (PARTITION BY ativo ORDER BY date) AS preco_anterior
    FROM precos_historicos
    WHERE date >= CURRENT_DATE - INTERVAL '1 year'
),
returns AS (
    SELECT
        ativo,
        date,
        (preco - preco_anterior) / NULLIF(preco_anterior, 0) AS retorno_diario
    FROM daily_returns
    WHERE preco_anterior IS NOT NULL
),
cumulative AS (
    SELECT
        ativo,
        date,
        retorno_diario,
        EXP(SUM(LN(1 + retorno_diario)) OVER (
            PARTITION BY ativo ORDER BY date
        )) - 1 AS retorno_acumulado
    FROM returns
)
SELECT
    ativo,
    MAX(date)                            AS ultima_data,
    ROUND(MAX(retorno_acumulado) * 100, 2) AS retorno_acumulado_pct,
    ROUND(AVG(retorno_diario) * 252 * 100, 2) AS retorno_anualizado_pct,
    ROUND(STDDEV(retorno_diario) * SQRT(252) * 100, 2) AS volatilidade_anualizada_pct,
    ROUND(
        (AVG(retorno_diario) * 252 - 0.1075)  -- Selic como risk-free
        / NULLIF(STDDEV(retorno_diario) * SQRT(252), 0),
        2
    ) AS sharpe_ratio,
    RANK() OVER (ORDER BY MAX(retorno_acumulado) DESC) AS ranking_retorno
FROM cumulative
GROUP BY ativo
ORDER BY ranking_retorno;


-- =============================================================
-- 02_client_segmentation.sql
-- Segmentação RFM em SQL puro
-- =============================================================

WITH rfm_base AS (
    SELECT
        cliente_id,
        MAX(data_transacao)                         AS ultima_compra,
        COUNT(DISTINCT id_transacao)                AS frequencia,
        SUM(valor)                                  AS valor_total,
        CURRENT_DATE - MAX(data_transacao)          AS recencia_dias
    FROM transacoes
    WHERE data_transacao >= CURRENT_DATE - INTERVAL '1 year'
    GROUP BY cliente_id
),
rfm_scores AS (
    SELECT
        cliente_id,
        recencia_dias,
        frequencia,
        valor_total,
        NTILE(5) OVER (ORDER BY recencia_dias ASC)  AS score_recencia,  -- menor = melhor
        NTILE(5) OVER (ORDER BY frequencia DESC)    AS score_frequencia,
        NTILE(5) OVER (ORDER BY valor_total DESC)   AS score_monetario
    FROM rfm_base
),
segmentos AS (
    SELECT
        cliente_id,
        score_recencia,
        score_frequencia,
        score_monetario,
        score_recencia + score_frequencia + score_monetario AS rfm_total,
        CASE
            WHEN score_recencia >= 4 AND score_frequencia >= 4 THEN 'Champions'
            WHEN score_recencia >= 3 AND score_frequencia >= 3 THEN 'Loyal Customers'
            WHEN score_recencia >= 4 AND score_frequencia <= 2 THEN 'New Customers'
            WHEN score_recencia <= 2 AND score_frequencia >= 3 THEN 'At Risk'
            WHEN score_recencia = 1 AND score_frequencia = 1 THEN 'Lost'
            ELSE 'Potential Loyalists'
        END AS segmento
    FROM rfm_scores
)
SELECT
    segmento,
    COUNT(cliente_id)               AS qtd_clientes,
    ROUND(AVG(rfm_total), 1)        AS rfm_medio,
    ROUND(COUNT(*) * 100.0
        / SUM(COUNT(*)) OVER (), 1) AS pct_base,
    -- Impacto estimado de negócio
    ROUND(SUM(valor_total), 2)      AS receita_total_segmento
FROM segmentos
GROUP BY segmento
ORDER BY rfm_medio DESC;


-- =============================================================
-- 03_profitability.sql
-- Rentabilidade por unidade de negócio com MoM growth
-- =============================================================

WITH monthly_metrics AS (
    SELECT
        unidade_negocio,
        DATE_TRUNC('month', data)                     AS mes,
        SUM(receita)                                  AS receita,
        SUM(custo)                                    AS custo,
        SUM(receita - custo)                          AS lucro_bruto,
        COUNT(DISTINCT cliente_id)                    AS clientes_ativos
    FROM transacoes t
    JOIN dim_produto p ON t.produto_id = p.id
    GROUP BY 1, 2
),
with_lag AS (
    SELECT *,
        LAG(lucro_bruto) OVER (
            PARTITION BY unidade_negocio ORDER BY mes
        )                                             AS lucro_mes_anterior,
        LAG(clientes_ativos) OVER (
            PARTITION BY unidade_negocio ORDER BY mes
        )                                             AS clientes_mes_anterior
    FROM monthly_metrics
)
SELECT
    unidade_negocio,
    mes,
    ROUND(receita, 2)                                 AS receita,
    ROUND(lucro_bruto, 2)                             AS lucro_bruto,
    ROUND(lucro_bruto / NULLIF(receita, 0) * 100, 2) AS margem_pct,
    ROUND(
        (lucro_bruto - lucro_mes_anterior)
        / NULLIF(lucro_mes_anterior, 0) * 100, 2
    )                                                 AS crescimento_mom_pct,
    clientes_ativos,
    ROUND(lucro_bruto / NULLIF(clientes_ativos, 0), 2) AS lucro_por_cliente,
    RANK() OVER (
        PARTITION BY mes ORDER BY lucro_bruto DESC
    )                                                 AS rank_rentabilidade
FROM with_lag
WHERE mes >= DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '6 months'
ORDER BY mes DESC, rank_rentabilidade;
