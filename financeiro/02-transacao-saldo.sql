\if :{?fatura_id}
\else
    \set fatura_id 2
\endif

BEGIN;

CREATE TABLE IF NOT EXISTS financeiro.contas_clientes (
    cliente_id bigint PRIMARY KEY,
    saldo      numeric(12, 2) NOT NULL CHECK (saldo >= 0)
);

CREATE TABLE IF NOT EXISTS financeiro.pagamentos (
    fatura_id bigint PRIMARY KEY REFERENCES financeiro.faturas (id),
    valor     numeric(12, 2) NOT NULL CHECK (valor > 0)
);

INSERT INTO financeiro.contas_clientes (cliente_id, saldo)
VALUES (1, 200.00), (2, 100.00)
ON CONFLICT (cliente_id) DO NOTHING;

COMMIT;

BEGIN;

WITH novo_pagamento AS (
    INSERT INTO financeiro.pagamentos (fatura_id, valor)
    SELECT id, valor_total
    FROM financeiro.faturas
    WHERE id = :'fatura_id'::bigint
    ON CONFLICT (fatura_id) DO NOTHING
    RETURNING fatura_id, valor
),
debito AS (
    UPDATE financeiro.contas_clientes AS conta
    SET saldo = conta.saldo - pagamento.valor
    FROM novo_pagamento AS pagamento
    JOIN financeiro.faturas AS fatura ON fatura.id = pagamento.fatura_id
    WHERE conta.cliente_id = fatura.cliente_id
      AND conta.saldo >= pagamento.valor
    RETURNING conta.cliente_id
)
SELECT EXISTS (SELECT 1 FROM debito) AS pagamento_aprovado
\gset

\if :pagamento_aprovado
    COMMIT;
    \echo Pagamento registrado.
\else
    ROLLBACK;
    \echo Pagamento recusado. Verifique a fatura e o saldo disponível.
\endif

SELECT conta.cliente_id,
       conta.saldo,
       pagamento.fatura_id IS NOT NULL AS fatura_paga
FROM financeiro.faturas AS fatura
JOIN financeiro.contas_clientes AS conta ON conta.cliente_id = fatura.cliente_id
LEFT JOIN financeiro.pagamentos AS pagamento ON pagamento.fatura_id = fatura.id
WHERE fatura.id = :'fatura_id'::bigint;
