BEGIN;

CREATE SCHEMA IF NOT EXISTS financeiro;

CREATE TABLE IF NOT EXISTS financeiro.faturas (
    id          bigint PRIMARY KEY,
    pedido_id   text NOT NULL UNIQUE,
    cliente_id  bigint NOT NULL,
    valor_total numeric(12, 2) NOT NULL CHECK (valor_total > 0)
);

INSERT INTO financeiro.faturas (id, pedido_id, cliente_id, valor_total)
VALUES (1, 'PED-001', 1, 149.90),
       (2, 'PED-002', 2, 350.10)
ON CONFLICT (id) DO NOTHING;

COMMIT;

SELECT SUM(valor_total) AS total_faturado
FROM financeiro.faturas;
