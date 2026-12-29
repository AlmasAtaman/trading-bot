SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: prevent_ledger_entry_mutation(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.prevent_ledger_entry_mutation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION 'ledger_entries are append-only and cannot be modified or deleted (attempted % on id=%)',
    TG_OP, OLD.id
    USING ERRCODE = 'restrict_violation';
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: accounts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.accounts (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    name character varying NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL,
    initial_cash numeric(18,4) NOT NULL,
    cash_balance numeric(18,4) NOT NULL,
    default_slippage_bps numeric(10,4) DEFAULT 5.0 NOT NULL,
    default_fee_bps numeric(10,4) DEFAULT 10.0 NOT NULL,
    status character varying DEFAULT 'active'::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_accounts_cash_balance_non_negative CHECK ((cash_balance >= (0)::numeric)),
    CONSTRAINT chk_accounts_fee_non_negative CHECK ((default_fee_bps >= (0)::numeric)),
    CONSTRAINT chk_accounts_initial_cash_positive CHECK ((initial_cash > (0)::numeric)),
    CONSTRAINT chk_accounts_slippage_non_negative CHECK ((default_slippage_bps >= (0)::numeric)),
    CONSTRAINT chk_accounts_status_valid CHECK (((status)::text = ANY (ARRAY[('active'::character varying)::text, ('suspended'::character varying)::text, ('closed'::character varying)::text])))
);


--
-- Name: accounts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.accounts_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: accounts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.accounts_id_seq OWNED BY public.accounts.id;


--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: audit_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.audit_events (
    id bigint NOT NULL,
    account_id bigint,
    user_id bigint,
    event_type character varying NOT NULL,
    severity character varying DEFAULT 'info'::character varying NOT NULL,
    entity_type character varying,
    entity_id bigint,
    message character varying NOT NULL,
    payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_audit_severity_valid CHECK (((severity)::text = ANY (ARRAY[('info'::character varying)::text, ('warning'::character varying)::text, ('error'::character varying)::text, ('critical'::character varying)::text])))
);


--
-- Name: audit_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.audit_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: audit_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.audit_events_id_seq OWNED BY public.audit_events.id;


--
-- Name: backtest_runs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.backtest_runs (
    id bigint NOT NULL,
    account_id bigint NOT NULL,
    strategy_id bigint,
    strategy_type character varying NOT NULL,
    symbol character varying NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    initial_capital numeric(18,4) NOT NULL,
    parameters jsonb DEFAULT '{}'::jsonb NOT NULL,
    slippage_bps numeric(10,4) DEFAULT 5.0 NOT NULL,
    fee_bps numeric(10,4) DEFAULT 10.0 NOT NULL,
    status character varying DEFAULT 'pending'::character varying NOT NULL,
    metrics jsonb DEFAULT '{}'::jsonb NOT NULL,
    equity_curve jsonb DEFAULT '[]'::jsonb NOT NULL,
    trades jsonb DEFAULT '[]'::jsonb NOT NULL,
    error_message text,
    completed_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_backtest_capital_positive CHECK ((initial_capital > (0)::numeric)),
    CONSTRAINT chk_backtest_date_range CHECK ((end_date >= start_date)),
    CONSTRAINT chk_backtest_status_valid CHECK (((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('running'::character varying)::text, ('completed'::character varying)::text, ('failed'::character varying)::text])))
);


--
-- Name: backtest_runs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.backtest_runs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: backtest_runs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.backtest_runs_id_seq OWNED BY public.backtest_runs.id;


--
-- Name: fills; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fills (
    id bigint NOT NULL,
    order_id bigint NOT NULL,
    account_id bigint NOT NULL,
    symbol character varying NOT NULL,
    side character varying NOT NULL,
    quantity numeric(18,6) NOT NULL,
    execution_price numeric(18,6) NOT NULL,
    notional_value numeric(18,4) NOT NULL,
    fee numeric(18,4) DEFAULT 0.0 NOT NULL,
    slippage numeric(18,4) DEFAULT 0.0 NOT NULL,
    realized_pnl numeric(18,4) DEFAULT 0.0 NOT NULL,
    execution_key character varying NOT NULL,
    executed_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_fills_exec_price_positive CHECK ((execution_price > (0)::numeric)),
    CONSTRAINT chk_fills_fee_non_negative CHECK ((fee >= (0)::numeric)),
    CONSTRAINT chk_fills_quantity_positive CHECK ((quantity > (0)::numeric)),
    CONSTRAINT chk_fills_side_valid CHECK (((side)::text = ANY (ARRAY[('BUY'::character varying)::text, ('SELL'::character varying)::text]))),
    CONSTRAINT chk_fills_slippage_non_negative CHECK ((slippage >= (0)::numeric))
);


--
-- Name: fills_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.fills_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: fills_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.fills_id_seq OWNED BY public.fills.id;


--
-- Name: ledger_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ledger_entries (
    id bigint NOT NULL,
    account_id bigint NOT NULL,
    fill_id bigint,
    transaction_id uuid NOT NULL,
    idempotency_key character varying NOT NULL,
    account_type character varying NOT NULL,
    entry_type character varying NOT NULL,
    amount numeric(18,4) NOT NULL,
    currency character varying DEFAULT 'USD'::character varying NOT NULL,
    description character varying DEFAULT ''::character varying NOT NULL,
    reverses_transaction_id uuid,
    created_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_ledger_account_type_valid CHECK (((account_type)::text = ANY (ARRAY[('cash'::character varying)::text, ('securities'::character varying)::text, ('trading_fees'::character varying)::text, ('realized_pnl'::character varying)::text, ('equity_capital'::character varying)::text]))),
    CONSTRAINT chk_ledger_amount_positive CHECK ((amount > (0)::numeric)),
    CONSTRAINT chk_ledger_entry_type_valid CHECK (((entry_type)::text = ANY (ARRAY[('DEBIT'::character varying)::text, ('CREDIT'::character varying)::text])))
);


--
-- Name: ledger_entries_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.ledger_entries_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: ledger_entries_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.ledger_entries_id_seq OWNED BY public.ledger_entries.id;


--
-- Name: market_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.market_data (
    id bigint NOT NULL,
    symbol character varying NOT NULL,
    timeframe character varying DEFAULT '1d'::character varying NOT NULL,
    open numeric(18,6) NOT NULL,
    high numeric(18,6) NOT NULL,
    low numeric(18,6) NOT NULL,
    close numeric(18,6) NOT NULL,
    volume numeric(22,4) DEFAULT 0.0 NOT NULL,
    recorded_at timestamp(6) without time zone NOT NULL,
    source character varying DEFAULT 'local_csv'::character varying NOT NULL,
    is_simulated boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_market_data_high_gte_low CHECK ((high >= low)),
    CONSTRAINT chk_market_data_prices_positive CHECK (((open > (0)::numeric) AND (high > (0)::numeric) AND (low > (0)::numeric) AND (close > (0)::numeric))),
    CONSTRAINT chk_market_data_volume_non_negative CHECK ((volume >= (0)::numeric))
);


--
-- Name: market_data_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.market_data_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: market_data_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.market_data_id_seq OWNED BY public.market_data.id;


--
-- Name: orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.orders (
    id bigint NOT NULL,
    account_id bigint NOT NULL,
    strategy_id bigint,
    strategy_signal_id bigint,
    symbol character varying NOT NULL,
    side character varying NOT NULL,
    order_type character varying NOT NULL,
    quantity numeric(18,6) NOT NULL,
    filled_quantity numeric(18,6) DEFAULT 0.0 NOT NULL,
    limit_price numeric(18,6),
    status character varying DEFAULT 'pending'::character varying NOT NULL,
    idempotency_key character varying NOT NULL,
    rejection_reason character varying,
    cancelled_at timestamp(6) without time zone,
    filled_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_orders_filled_qty_bounds CHECK (((filled_quantity >= (0)::numeric) AND (filled_quantity <= quantity))),
    CONSTRAINT chk_orders_limit_price_required CHECK ((((order_type)::text <> 'LIMIT'::text) OR ((limit_price IS NOT NULL) AND (limit_price > (0)::numeric)))),
    CONSTRAINT chk_orders_quantity_positive CHECK ((quantity > (0)::numeric)),
    CONSTRAINT chk_orders_side_valid CHECK (((side)::text = ANY (ARRAY[('BUY'::character varying)::text, ('SELL'::character varying)::text]))),
    CONSTRAINT chk_orders_status_valid CHECK (((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('partially_filled'::character varying)::text, ('filled'::character varying)::text, ('cancelled'::character varying)::text, ('rejected'::character varying)::text]))),
    CONSTRAINT chk_orders_type_valid CHECK (((order_type)::text = ANY (ARRAY[('MARKET'::character varying)::text, ('LIMIT'::character varying)::text])))
);


--
-- Name: orders_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.orders_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: orders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.orders_id_seq OWNED BY public.orders.id;


--
-- Name: positions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.positions (
    id bigint NOT NULL,
    account_id bigint NOT NULL,
    symbol character varying NOT NULL,
    quantity numeric(18,6) DEFAULT 0.0 NOT NULL,
    average_entry_price numeric(18,6) DEFAULT 0.0 NOT NULL,
    realized_pnl numeric(18,4) DEFAULT 0.0 NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_positions_avg_price_non_negative CHECK ((average_entry_price >= (0)::numeric)),
    CONSTRAINT chk_positions_quantity_non_negative CHECK ((quantity >= (0)::numeric))
);


--
-- Name: positions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.positions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: positions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.positions_id_seq OWNED BY public.positions.id;


--
-- Name: reconciliation_reports; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reconciliation_reports (
    id bigint NOT NULL,
    account_id bigint NOT NULL,
    status character varying NOT NULL,
    severity character varying DEFAULT 'none'::character varying NOT NULL,
    triggered_by character varying DEFAULT 'manual'::character varying NOT NULL,
    checks_performed integer DEFAULT 0 NOT NULL,
    discrepancies_count integer DEFAULT 0 NOT NULL,
    checks jsonb DEFAULT '[]'::jsonb NOT NULL,
    discrepancies jsonb DEFAULT '[]'::jsonb NOT NULL,
    summary jsonb DEFAULT '{}'::jsonb NOT NULL,
    executed_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_recon_severity_valid CHECK (((severity)::text = ANY (ARRAY[('none'::character varying)::text, ('warning'::character varying)::text, ('critical'::character varying)::text]))),
    CONSTRAINT chk_recon_status_valid CHECK (((status)::text = ANY (ARRAY[('passed'::character varying)::text, ('failed'::character varying)::text])))
);


--
-- Name: reconciliation_reports_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.reconciliation_reports_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: reconciliation_reports_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.reconciliation_reports_id_seq OWNED BY public.reconciliation_reports.id;


--
-- Name: risk_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.risk_settings (
    id bigint NOT NULL,
    account_id bigint NOT NULL,
    max_position_size numeric(18,4) DEFAULT 25000.0 NOT NULL,
    max_order_quantity numeric(18,6) DEFAULT 1000.0 NOT NULL,
    max_daily_loss numeric(18,4) DEFAULT 2500.0 NOT NULL,
    max_portfolio_exposure numeric(6,4) DEFAULT 0.95 NOT NULL,
    max_open_orders integer DEFAULT 20 NOT NULL,
    trading_enabled boolean DEFAULT true NOT NULL,
    kill_switch_active boolean DEFAULT false NOT NULL,
    kill_switch_reason text,
    kill_switch_activated_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_risk_max_daily_loss CHECK ((max_daily_loss > (0)::numeric)),
    CONSTRAINT chk_risk_max_exposure CHECK (((max_portfolio_exposure > (0)::numeric) AND (max_portfolio_exposure <= (1)::numeric))),
    CONSTRAINT chk_risk_max_open_orders CHECK ((max_open_orders > 0)),
    CONSTRAINT chk_risk_max_order_quantity CHECK ((max_order_quantity > (0)::numeric)),
    CONSTRAINT chk_risk_max_position_size CHECK ((max_position_size > (0)::numeric))
);


--
-- Name: risk_settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.risk_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: risk_settings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.risk_settings_id_seq OWNED BY public.risk_settings.id;


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: strategies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.strategies (
    id bigint NOT NULL,
    account_id bigint NOT NULL,
    name character varying NOT NULL,
    strategy_type character varying NOT NULL,
    symbol character varying NOT NULL,
    configuration jsonb DEFAULT '{}'::jsonb NOT NULL,
    status character varying DEFAULT 'paused'::character varying NOT NULL,
    last_evaluated_at timestamp(6) without time zone,
    last_signal_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_strategies_status_valid CHECK (((status)::text = ANY (ARRAY[('active'::character varying)::text, ('paused'::character varying)::text, ('archived'::character varying)::text]))),
    CONSTRAINT chk_strategies_type_valid CHECK (((strategy_type)::text = ANY (ARRAY[('moving_average_crossover'::character varying)::text, ('rsi'::character varying)::text])))
);


--
-- Name: strategies_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.strategies_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: strategies_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.strategies_id_seq OWNED BY public.strategies.id;


--
-- Name: strategy_signals; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.strategy_signals (
    id bigint NOT NULL,
    strategy_id bigint NOT NULL,
    account_id bigint NOT NULL,
    market_datum_id bigint,
    symbol character varying NOT NULL,
    signal_type character varying NOT NULL,
    price numeric(18,6) NOT NULL,
    market_timestamp timestamp(6) without time zone NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
    status character varying DEFAULT 'generated'::character varying NOT NULL,
    rejection_reason character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT chk_signals_status_valid CHECK (((status)::text = ANY (ARRAY[('generated'::character varying)::text, ('ordered'::character varying)::text, ('rejected'::character varying)::text, ('skipped'::character varying)::text]))),
    CONSTRAINT chk_signals_type_valid CHECK (((signal_type)::text = ANY (ARRAY[('BUY'::character varying)::text, ('SELL'::character varying)::text])))
);


--
-- Name: strategy_signals_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.strategy_signals_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: strategy_signals_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.strategy_signals_id_seq OWNED BY public.strategy_signals.id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id bigint NOT NULL,
    email character varying NOT NULL,
    password_digest character varying NOT NULL,
    full_name character varying DEFAULT ''::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: accounts id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accounts ALTER COLUMN id SET DEFAULT nextval('public.accounts_id_seq'::regclass);


--
-- Name: audit_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_events ALTER COLUMN id SET DEFAULT nextval('public.audit_events_id_seq'::regclass);


--
-- Name: backtest_runs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.backtest_runs ALTER COLUMN id SET DEFAULT nextval('public.backtest_runs_id_seq'::regclass);


--
-- Name: fills id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fills ALTER COLUMN id SET DEFAULT nextval('public.fills_id_seq'::regclass);


--
-- Name: ledger_entries id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries ALTER COLUMN id SET DEFAULT nextval('public.ledger_entries_id_seq'::regclass);


--
-- Name: market_data id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_data ALTER COLUMN id SET DEFAULT nextval('public.market_data_id_seq'::regclass);


--
-- Name: orders id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders ALTER COLUMN id SET DEFAULT nextval('public.orders_id_seq'::regclass);


--
-- Name: positions id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.positions ALTER COLUMN id SET DEFAULT nextval('public.positions_id_seq'::regclass);


--
-- Name: reconciliation_reports id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reconciliation_reports ALTER COLUMN id SET DEFAULT nextval('public.reconciliation_reports_id_seq'::regclass);


--
-- Name: risk_settings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.risk_settings ALTER COLUMN id SET DEFAULT nextval('public.risk_settings_id_seq'::regclass);


--
-- Name: strategies id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.strategies ALTER COLUMN id SET DEFAULT nextval('public.strategies_id_seq'::regclass);


--
-- Name: strategy_signals id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.strategy_signals ALTER COLUMN id SET DEFAULT nextval('public.strategy_signals_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Name: accounts accounts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accounts
    ADD CONSTRAINT accounts_pkey PRIMARY KEY (id);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: audit_events audit_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_events
    ADD CONSTRAINT audit_events_pkey PRIMARY KEY (id);


--
-- Name: backtest_runs backtest_runs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.backtest_runs
    ADD CONSTRAINT backtest_runs_pkey PRIMARY KEY (id);


--
-- Name: fills fills_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fills
    ADD CONSTRAINT fills_pkey PRIMARY KEY (id);


--
-- Name: ledger_entries ledger_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT ledger_entries_pkey PRIMARY KEY (id);


--
-- Name: market_data market_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_data
    ADD CONSTRAINT market_data_pkey PRIMARY KEY (id);


--
-- Name: orders orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_pkey PRIMARY KEY (id);


--
-- Name: positions positions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.positions
    ADD CONSTRAINT positions_pkey PRIMARY KEY (id);


--
-- Name: reconciliation_reports reconciliation_reports_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reconciliation_reports
    ADD CONSTRAINT reconciliation_reports_pkey PRIMARY KEY (id);


--
-- Name: risk_settings risk_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.risk_settings
    ADD CONSTRAINT risk_settings_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: strategies strategies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.strategies
    ADD CONSTRAINT strategies_pkey PRIMARY KEY (id);


--
-- Name: strategy_signals strategy_signals_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.strategy_signals
    ADD CONSTRAINT strategy_signals_pkey PRIMARY KEY (id);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: idx_fills_execution_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_fills_execution_key ON public.fills USING btree (execution_key);


--
-- Name: idx_ledger_idempotency_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_ledger_idempotency_key ON public.ledger_entries USING btree (idempotency_key);


--
-- Name: idx_ledger_unique_fill_posting; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_ledger_unique_fill_posting ON public.ledger_entries USING btree (fill_id, account_type, entry_type) WHERE ((fill_id IS NOT NULL) AND (reverses_transaction_id IS NULL));


--
-- Name: idx_market_data_symbol_tf_time; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_market_data_symbol_tf_time ON public.market_data USING btree (symbol, timeframe, recorded_at);


--
-- Name: idx_market_data_symbol_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_market_data_symbol_time ON public.market_data USING btree (symbol, recorded_at);


--
-- Name: idx_orders_account_idempotency_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_orders_account_idempotency_key ON public.orders USING btree (account_id, idempotency_key);


--
-- Name: idx_positions_account_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_positions_account_symbol ON public.positions USING btree (account_id, symbol);


--
-- Name: idx_strategy_signals_dedup; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_strategy_signals_dedup ON public.strategy_signals USING btree (strategy_id, market_timestamp, signal_type);


--
-- Name: index_accounts_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_accounts_on_user_id ON public.accounts USING btree (user_id);


--
-- Name: index_audit_events_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_audit_events_on_account_id ON public.audit_events USING btree (account_id);


--
-- Name: index_audit_events_on_account_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_audit_events_on_account_id_and_created_at ON public.audit_events USING btree (account_id, created_at);


--
-- Name: index_audit_events_on_event_type_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_audit_events_on_event_type_and_created_at ON public.audit_events USING btree (event_type, created_at);


--
-- Name: index_audit_events_on_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_audit_events_on_user_id ON public.audit_events USING btree (user_id);


--
-- Name: index_backtest_runs_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_backtest_runs_on_account_id ON public.backtest_runs USING btree (account_id);


--
-- Name: index_backtest_runs_on_account_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_backtest_runs_on_account_id_and_created_at ON public.backtest_runs USING btree (account_id, created_at);


--
-- Name: index_backtest_runs_on_strategy_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_backtest_runs_on_strategy_id ON public.backtest_runs USING btree (strategy_id);


--
-- Name: index_fills_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_fills_on_account_id ON public.fills USING btree (account_id);


--
-- Name: index_fills_on_account_id_and_executed_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_fills_on_account_id_and_executed_at ON public.fills USING btree (account_id, executed_at);


--
-- Name: index_fills_on_account_id_and_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_fills_on_account_id_and_symbol ON public.fills USING btree (account_id, symbol);


--
-- Name: index_fills_on_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_fills_on_order_id ON public.fills USING btree (order_id);


--
-- Name: index_ledger_entries_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_ledger_entries_on_account_id ON public.ledger_entries USING btree (account_id);


--
-- Name: index_ledger_entries_on_account_id_and_account_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_ledger_entries_on_account_id_and_account_type ON public.ledger_entries USING btree (account_id, account_type);


--
-- Name: index_ledger_entries_on_account_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_ledger_entries_on_account_id_and_created_at ON public.ledger_entries USING btree (account_id, created_at);


--
-- Name: index_ledger_entries_on_fill_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_ledger_entries_on_fill_id ON public.ledger_entries USING btree (fill_id);


--
-- Name: index_ledger_entries_on_transaction_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_ledger_entries_on_transaction_id ON public.ledger_entries USING btree (transaction_id);


--
-- Name: index_orders_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_orders_on_account_id ON public.orders USING btree (account_id);


--
-- Name: index_orders_on_account_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_orders_on_account_id_and_created_at ON public.orders USING btree (account_id, created_at);


--
-- Name: index_orders_on_account_id_and_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_orders_on_account_id_and_status ON public.orders USING btree (account_id, status);


--
-- Name: index_orders_on_status_and_order_type_and_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_orders_on_status_and_order_type_and_symbol ON public.orders USING btree (status, order_type, symbol);


--
-- Name: index_orders_on_strategy_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_orders_on_strategy_id ON public.orders USING btree (strategy_id);


--
-- Name: index_orders_on_strategy_signal_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_orders_on_strategy_signal_id ON public.orders USING btree (strategy_signal_id);


--
-- Name: index_positions_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_positions_on_account_id ON public.positions USING btree (account_id);


--
-- Name: index_reconciliation_reports_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_reconciliation_reports_on_account_id ON public.reconciliation_reports USING btree (account_id);


--
-- Name: index_reconciliation_reports_on_account_id_and_executed_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_reconciliation_reports_on_account_id_and_executed_at ON public.reconciliation_reports USING btree (account_id, executed_at);


--
-- Name: index_risk_settings_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_risk_settings_on_account_id ON public.risk_settings USING btree (account_id);


--
-- Name: index_strategies_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_strategies_on_account_id ON public.strategies USING btree (account_id);


--
-- Name: index_strategies_on_account_id_and_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_strategies_on_account_id_and_status ON public.strategies USING btree (account_id, status);


--
-- Name: index_strategies_on_account_id_and_symbol; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_strategies_on_account_id_and_symbol ON public.strategies USING btree (account_id, symbol);


--
-- Name: index_strategy_signals_on_account_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_strategy_signals_on_account_id ON public.strategy_signals USING btree (account_id);


--
-- Name: index_strategy_signals_on_account_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_strategy_signals_on_account_id_and_created_at ON public.strategy_signals USING btree (account_id, created_at);


--
-- Name: index_strategy_signals_on_market_datum_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_strategy_signals_on_market_datum_id ON public.strategy_signals USING btree (market_datum_id);


--
-- Name: index_strategy_signals_on_strategy_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_strategy_signals_on_strategy_id ON public.strategy_signals USING btree (strategy_id);


--
-- Name: index_users_on_lower_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_lower_email ON public.users USING btree (lower((email)::text));


--
-- Name: ledger_entries trg_ledger_entries_append_only; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_ledger_entries_append_only BEFORE DELETE OR UPDATE ON public.ledger_entries FOR EACH ROW EXECUTE FUNCTION public.prevent_ledger_entry_mutation();


--
-- Name: orders fk_rails_144e25bef6; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT fk_rails_144e25bef6 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: backtest_runs fk_rails_1f840025ae; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.backtest_runs
    ADD CONSTRAINT fk_rails_1f840025ae FOREIGN KEY (strategy_id) REFERENCES public.strategies(id);


--
-- Name: ledger_entries fk_rails_2cfe6bdda5; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT fk_rails_2cfe6bdda5 FOREIGN KEY (fill_id) REFERENCES public.fills(id);


--
-- Name: audit_events fk_rails_44bde68437; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_events
    ADD CONSTRAINT fk_rails_44bde68437 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: positions fk_rails_4ccd9a0798; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.positions
    ADD CONSTRAINT fk_rails_4ccd9a0798 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: strategy_signals fk_rails_6aa37df650; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.strategy_signals
    ADD CONSTRAINT fk_rails_6aa37df650 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: strategies fk_rails_724cbfabf5; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.strategies
    ADD CONSTRAINT fk_rails_724cbfabf5 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: ledger_entries fk_rails_95dd992850; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT fk_rails_95dd992850 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: accounts fk_rails_b1e30bebc8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.accounts
    ADD CONSTRAINT fk_rails_b1e30bebc8 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: orders fk_rails_b293143f63; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT fk_rails_b293143f63 FOREIGN KEY (strategy_id) REFERENCES public.strategies(id);


--
-- Name: backtest_runs fk_rails_c2745ffee8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.backtest_runs
    ADD CONSTRAINT fk_rails_c2745ffee8 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: orders fk_rails_cf454813bb; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT fk_rails_cf454813bb FOREIGN KEY (strategy_signal_id) REFERENCES public.strategy_signals(id);


--
-- Name: audit_events fk_rails_d27dff91d1; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_events
    ADD CONSTRAINT fk_rails_d27dff91d1 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: strategy_signals fk_rails_d61ea1de73; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.strategy_signals
    ADD CONSTRAINT fk_rails_d61ea1de73 FOREIGN KEY (strategy_id) REFERENCES public.strategies(id);


--
-- Name: reconciliation_reports fk_rails_de0dd0da45; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reconciliation_reports
    ADD CONSTRAINT fk_rails_de0dd0da45 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: fills fk_rails_e12a7f5a74; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fills
    ADD CONSTRAINT fk_rails_e12a7f5a74 FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: strategy_signals fk_rails_e37fe59afc; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.strategy_signals
    ADD CONSTRAINT fk_rails_e37fe59afc FOREIGN KEY (market_datum_id) REFERENCES public.market_data(id);


--
-- Name: fills fk_rails_e8cfb41256; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fills
    ADD CONSTRAINT fk_rails_e8cfb41256 FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- Name: risk_settings fk_rails_f4744611db; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.risk_settings
    ADD CONSTRAINT fk_rails_f4744611db FOREIGN KEY (account_id) REFERENCES public.accounts(id);


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20250101000008'),
('20250101000007'),
('20250101000006'),
('20250101000005'),
('20250101000004'),
('20250101000003'),
('20250101000002'),
('20250101000001');

