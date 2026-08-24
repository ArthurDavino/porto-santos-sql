-- ============================================================
-- Projeto: operacoes de exportacao do Porto de Santos
-- Dados sinteticos, PostgreSQL (testado em Supabase)
-- ============================================================


-- ------------------------------------------------------------
-- 1. TABELAS
-- ------------------------------------------------------------

CREATE TABLE exportadoras (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome TEXT NOT NULL,
    setor TEXT NOT NULL,
    estado CHAR(2) NOT NULL
);

CREATE TABLE navios (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome TEXT NOT NULL,
    tipo TEXT NOT NULL,
    capacidade_toneladas NUMERIC(10,2) NOT NULL CHECK (capacidade_toneladas > 0)
);

CREATE TABLE portos_destino (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome TEXT NOT NULL,
    pais TEXT NOT NULL
);

CREATE TABLE cambio (
    data DATE PRIMARY KEY,
    cotacao_usd_brl NUMERIC(6,4) NOT NULL CHECK (cotacao_usd_brl > 0)
);

CREATE TABLE cargas (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    produto TEXT NOT NULL,
    peso_toneladas NUMERIC(10,2) NOT NULL CHECK (peso_toneladas > 0),
    exportadora_id INTEGER NOT NULL REFERENCES exportadoras(id),
    navio_id INTEGER NOT NULL REFERENCES navios(id),
    porto_destino_id INTEGER NOT NULL REFERENCES portos_destino(id),
    data_embarque DATE NOT NULL
);


-- ------------------------------------------------------------
-- 2. DADOS DE REFERENCIA
-- ------------------------------------------------------------

INSERT INTO exportadoras (nome, setor, estado) VALUES
('Cerrado Grãos Exportação', 'Soja e Milho', 'MT'),
('Litoral Açúcar e Álcool', 'Açúcar', 'SP'),
('Vale Celulose Papel', 'Celulose', 'SP'),
('Pampa Carnes', 'Carne Bovina', 'RS'),
('Serra Café Export', 'Café', 'MG'),
('Cítrico Sul Sucos', 'Suco de Laranja', 'SP'),
('Planalto Algodão', 'Algodão', 'GO'),
('Bandeirantes Grãos', 'Soja e Milho', 'PR');

INSERT INTO navios (nome, tipo, capacidade_toneladas) VALUES
('Estrela do Atlântico', 'Graneleiro', 65000.00),
('Horizonte Azul', 'Graneleiro', 58000.00),
('Nau Santista', 'Porta-contêineres', 42000.00),
('Cruzeiro do Sul', 'Porta-contêineres', 38000.00),
('Vento Norte', 'Graneleiro', 72000.00),
('Baía Verde', 'Tanque', 30000.00),
('Costa Brasileira', 'Porta-contêineres', 45000.00);

INSERT INTO portos_destino (nome, pais) VALUES
('Roterdã', 'Países Baixos'),
('Xangai', 'China'),
('Houston', 'Estados Unidos'),
('Hamburgo', 'Alemanha'),
('Buenos Aires', 'Argentina'),
('Antuérpia', 'Bélgica'),
('Tóquio', 'Japão'),
('Busan', 'Coreia do Sul');


-- ------------------------------------------------------------
-- 3. CAMBIO (dois anos de dias uteis, gerados com generate_series)
-- ------------------------------------------------------------

INSERT INTO cambio (data, cotacao_usd_brl)
SELECT
    d::date AS data,
    ROUND((4.90
           + (EXTRACT(DAY FROM d - DATE '2023-01-01')) * 0.0004
           + 0.15 * SIN(EXTRACT(DAY FROM d - DATE '2023-01-01') / 25.0)
           + (RANDOM() - 0.5) * 0.06
          )::numeric, 4) AS cotacao_usd_brl
FROM generate_series(DATE '2023-01-01', DATE '2024-12-31', INTERVAL '1 day') AS d
WHERE EXTRACT(ISODOW FROM d) BETWEEN 1 AND 5;


-- ------------------------------------------------------------
-- 4. CARGAS (400 registros sinteticos, sorteio aleatorio por
-- linha usando indexacao de array, nao usa ORDER BY random()
-- LIMIT 1 porque essa forma nao randomiza por linha no Postgres)
-- ------------------------------------------------------------

WITH ref_exp AS (SELECT array_agg(id) AS ids FROM exportadoras),
     ref_nav AS (SELECT array_agg(id) AS ids FROM navios),
     ref_porto AS (SELECT array_agg(id) AS ids FROM portos_destino),
     sorteio AS (
         SELECT
             s.i,
             ref_exp.ids[1 + floor(random()*array_length(ref_exp.ids,1))::int] AS exportadora_id,
             ref_nav.ids[1 + floor(random()*array_length(ref_nav.ids,1))::int] AS navio_id,
             ref_porto.ids[1 + floor(random()*array_length(ref_porto.ids,1))::int] AS porto_destino_id,
             ROUND((500 + random()*4500)::numeric, 2) AS peso_toneladas,
             (DATE '2023-01-01' + floor(random()*730)::int) AS data_embarque
         FROM generate_series(1,400) AS s(i)
         CROSS JOIN ref_exp CROSS JOIN ref_nav CROSS JOIN ref_porto
     )
INSERT INTO cargas (produto, peso_toneladas, exportadora_id, navio_id, porto_destino_id, data_embarque)
SELECT
    CASE ex.setor
        WHEN 'Soja e Milho' THEN (ARRAY['Soja','Milho'])[1 + floor(random()*2)::int]
        ELSE ex.setor
    END AS produto,
    sorteio.peso_toneladas,
    sorteio.exportadora_id,
    sorteio.navio_id,
    sorteio.porto_destino_id,
    sorteio.data_embarque
FROM sorteio
JOIN exportadoras ex ON ex.id = sorteio.exportadora_id;


-- ------------------------------------------------------------
-- 5. CONSULTAS DE ANALISE
-- ------------------------------------------------------------

-- 5.1 Volume exportado por mes (agregacao simples)
SELECT
    DATE_TRUNC('month', data_embarque)::date AS mes,
    COUNT(*) AS qtd_cargas,
    ROUND(SUM(peso_toneladas), 2) AS volume_total_toneladas
FROM cargas
GROUP BY mes
ORDER BY mes;

-- 5.2 Volume total por exportadora (JOIN)
SELECT
    e.nome AS exportadora,
    e.setor,
    COUNT(c.id) AS qtd_cargas,
    ROUND(SUM(c.peso_toneladas), 2) AS volume_total_toneladas
FROM cargas c
JOIN exportadoras e ON c.exportadora_id = e.id
GROUP BY e.nome, e.setor
ORDER BY volume_total_toneladas DESC;

-- 5.3 Ranking das exportadoras por volume (window function: RANK)
SELECT
    e.nome AS exportadora,
    ROUND(SUM(c.peso_toneladas), 2) AS volume_total,
    RANK() OVER (ORDER BY SUM(c.peso_toneladas) DESC) AS posicao
FROM cargas c
JOIN exportadoras e ON c.exportadora_id = e.id
GROUP BY e.nome;

-- 5.4 Variacao percentual do volume mes a mes (window function: LAG)
WITH volume_mensal AS (
    SELECT
        DATE_TRUNC('month', data_embarque)::date AS mes,
        SUM(peso_toneladas) AS volume
    FROM cargas
    GROUP BY mes
)
SELECT
    mes,
    ROUND(volume, 2) AS volume_toneladas,
    ROUND(LAG(volume) OVER (ORDER BY mes), 2) AS volume_mes_anterior,
    ROUND(100 * (volume - LAG(volume) OVER (ORDER BY mes)) / LAG(volume) OVER (ORDER BY mes), 2) AS variacao_percentual
FROM volume_mensal
ORDER BY mes;

-- 5.5 Media movel de 3 meses (window function: AVG com janela)
WITH volume_mensal AS (
    SELECT
        DATE_TRUNC('month', data_embarque)::date AS mes,
        SUM(peso_toneladas) AS volume
    FROM cargas
    GROUP BY mes
)
SELECT
    mes,
    ROUND(volume, 2) AS volume_toneladas,
    ROUND(AVG(volume) OVER (ORDER BY mes ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS media_movel_3_meses
FROM volume_mensal
ORDER BY mes;

-- 5.6 Volume exportado cruzado com o cambio (CTE encadeada)
WITH volume_mensal AS (
    SELECT
        DATE_TRUNC('month', data_embarque)::date AS mes,
        SUM(peso_toneladas) AS volume_toneladas
    FROM cargas
    GROUP BY mes
),
cambio_mensal AS (
    SELECT
        DATE_TRUNC('month', data)::date AS mes,
        ROUND(AVG(cotacao_usd_brl), 4) AS cotacao_media
    FROM cambio
    GROUP BY mes
),
comparativo AS (
    SELECT
        v.mes,
        v.volume_toneladas,
        c.cotacao_media,
        LAG(v.volume_toneladas) OVER (ORDER BY v.mes) AS volume_mes_anterior
    FROM volume_mensal v
    JOIN cambio_mensal c ON v.mes = c.mes
)
SELECT
    mes,
    ROUND(volume_toneladas, 2) AS volume_toneladas,
    cotacao_media,
    CASE
        WHEN volume_mes_anterior IS NULL THEN 'sem comparativo'
        WHEN volume_toneladas > volume_mes_anterior THEN 'cresceu'
        ELSE 'caiu'
    END AS tendencia_volume
FROM comparativo
ORDER BY mes;


-- ------------------------------------------------------------
-- 6. VIEW FINAL
-- ------------------------------------------------------------

CREATE VIEW vw_cargas_detalhado AS
SELECT
    c.id,
    c.data_embarque,
    c.produto,
    c.peso_toneladas,
    e.nome AS exportadora,
    e.setor,
    e.estado AS estado_origem,
    n.nome AS navio,
    n.tipo AS tipo_navio,
    p.nome AS porto_destino,
    p.pais AS pais_destino
FROM cargas c
JOIN exportadoras e ON c.exportadora_id = e.id
JOIN navios n ON c.navio_id = n.id
JOIN portos_destino p ON c.porto_destino_id = p.id;

-- Exemplo de uso da view: volume por pais de destino
SELECT
    pais_destino,
    COUNT(*) AS qtd_cargas,
    ROUND(SUM(peso_toneladas), 2) AS volume_toneladas
FROM vw_cargas_detalhado
GROUP BY pais_destino
ORDER BY volume_toneladas DESC;
