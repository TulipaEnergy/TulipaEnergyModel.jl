NAME
ROWS
 N  OBJ
 L  max_output_flows_limit_aggregated_vintage_method[ens,2030,1,1:1]
 L  max_output_flows_limit_aggregated_vintage_method[ens,2030,1,2:2]
 L  max_output_flows_limit_aggregated_vintage_method[ens,2030,1,3:3]
 L  max_output_flows_limit_aggregated_vintage_method[ens,2030,2,1:1]
 L  max_output_flows_limit_aggregated_vintage_method[ens,2030,2,2:2]
 L  max_output_flows_limit_aggregated_vintage_method[ens,2030,2,3:3]
 L  max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,1:1]
 L  max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,2:2]
 L  max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,3:3]
 L  max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,1:1]
 L  max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,2:2]
 L  max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,3:3]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,1,1:1]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,1,2:2]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,1,3:3]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,2,1:1]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,2,2:2]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,2,3:3]
 G  scenario_tail_excess[1]
 G  scenario_tail_excess[2]
 E  consumer_balance[demand,2030,1,1:1]
 E  consumer_balance[demand,2030,1,2:2]
 E  consumer_balance[demand,2030,1,3:3]
 E  consumer_balance[demand,2030,2,1:1]
 E  consumer_balance[demand,2030,2,2:2]
 E  consumer_balance[demand,2030,2,3:3]
COLUMNS
    flow[(wind,demand),2030,1,1:1] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,1:1] 1
    flow[(wind,demand),2030,1,1:1] consumer_balance[demand,2030,1,1:1] 1
    flow[(wind,demand),2030,1,2:2] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,2:2] 1
    flow[(wind,demand),2030,1,2:2] consumer_balance[demand,2030,1,2:2] 1
    flow[(wind,demand),2030,1,3:3] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,3:3] 1
    flow[(wind,demand),2030,1,3:3] consumer_balance[demand,2030,1,3:3] 1
    flow[(ocgt,demand),2030,1,1:1] max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,1:1] 1
    flow[(ocgt,demand),2030,1,1:1] scenario_tail_excess[1] -0.15000000000000002
    flow[(ocgt,demand),2030,1,1:1] consumer_balance[demand,2030,1,1:1] 1
    flow[(ocgt,demand),2030,1,1:1] OBJ 0.045000000000000005
    flow[(ocgt,demand),2030,1,2:2] max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,2:2] 1
    flow[(ocgt,demand),2030,1,2:2] scenario_tail_excess[1] -0.15000000000000002
    flow[(ocgt,demand),2030,1,2:2] consumer_balance[demand,2030,1,2:2] 1
    flow[(ocgt,demand),2030,1,2:2] OBJ 0.045000000000000005
    flow[(ocgt,demand),2030,1,3:3] max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,3:3] 1
    flow[(ocgt,demand),2030,1,3:3] scenario_tail_excess[1] -0.15000000000000002
    flow[(ocgt,demand),2030,1,3:3] consumer_balance[demand,2030,1,3:3] 1
    flow[(ocgt,demand),2030,1,3:3] OBJ 0.045000000000000005
    flow[(ens,demand),2030,1,1:1] max_output_flows_limit_aggregated_vintage_method[ens,2030,1,1:1] 1
    flow[(ens,demand),2030,1,1:1] scenario_tail_excess[1] -1.5
    flow[(ens,demand),2030,1,1:1] consumer_balance[demand,2030,1,1:1] 1
    flow[(ens,demand),2030,1,1:1] OBJ 0.44999999999999996
    flow[(ens,demand),2030,1,2:2] max_output_flows_limit_aggregated_vintage_method[ens,2030,1,2:2] 1
    flow[(ens,demand),2030,1,2:2] scenario_tail_excess[1] -1.5
    flow[(ens,demand),2030,1,2:2] consumer_balance[demand,2030,1,2:2] 1
    flow[(ens,demand),2030,1,2:2] OBJ 0.44999999999999996
    flow[(ens,demand),2030,1,3:3] max_output_flows_limit_aggregated_vintage_method[ens,2030,1,3:3] 1
    flow[(ens,demand),2030,1,3:3] scenario_tail_excess[1] -1.5
    flow[(ens,demand),2030,1,3:3] consumer_balance[demand,2030,1,3:3] 1
    flow[(ens,demand),2030,1,3:3] OBJ 0.44999999999999996
    flow[(wind,demand),2030,2,1:1] max_output_flows_limit_aggregated_vintage_method[wind,2030,2,1:1] 1
    flow[(wind,demand),2030,2,1:1] consumer_balance[demand,2030,2,1:1] 1
    flow[(wind,demand),2030,2,2:2] max_output_flows_limit_aggregated_vintage_method[wind,2030,2,2:2] 1
    flow[(wind,demand),2030,2,2:2] consumer_balance[demand,2030,2,2:2] 1
    flow[(wind,demand),2030,2,3:3] max_output_flows_limit_aggregated_vintage_method[wind,2030,2,3:3] 1
    flow[(wind,demand),2030,2,3:3] consumer_balance[demand,2030,2,3:3] 1
    flow[(ocgt,demand),2030,2,1:1] max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,1:1] 1
    flow[(ocgt,demand),2030,2,1:1] scenario_tail_excess[2] -0.15000000000000002
    flow[(ocgt,demand),2030,2,1:1] consumer_balance[demand,2030,2,1:1] 1
    flow[(ocgt,demand),2030,2,1:1] OBJ 0.030000000000000006
    flow[(ocgt,demand),2030,2,2:2] max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,2:2] 1
    flow[(ocgt,demand),2030,2,2:2] scenario_tail_excess[2] -0.15000000000000002
    flow[(ocgt,demand),2030,2,2:2] consumer_balance[demand,2030,2,2:2] 1
    flow[(ocgt,demand),2030,2,2:2] OBJ 0.030000000000000006
    flow[(ocgt,demand),2030,2,3:3] max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,3:3] 1
    flow[(ocgt,demand),2030,2,3:3] scenario_tail_excess[2] -0.15000000000000002
    flow[(ocgt,demand),2030,2,3:3] consumer_balance[demand,2030,2,3:3] 1
    flow[(ocgt,demand),2030,2,3:3] OBJ 0.030000000000000006
    flow[(ens,demand),2030,2,1:1] max_output_flows_limit_aggregated_vintage_method[ens,2030,2,1:1] 1
    flow[(ens,demand),2030,2,1:1] scenario_tail_excess[2] -1.5
    flow[(ens,demand),2030,2,1:1] consumer_balance[demand,2030,2,1:1] 1
    flow[(ens,demand),2030,2,1:1] OBJ 0.30000000000000004
    flow[(ens,demand),2030,2,2:2] max_output_flows_limit_aggregated_vintage_method[ens,2030,2,2:2] 1
    flow[(ens,demand),2030,2,2:2] scenario_tail_excess[2] -1.5
    flow[(ens,demand),2030,2,2:2] consumer_balance[demand,2030,2,2:2] 1
    flow[(ens,demand),2030,2,2:2] OBJ 0.30000000000000004
    flow[(ens,demand),2030,2,3:3] max_output_flows_limit_aggregated_vintage_method[ens,2030,2,3:3] 1
    flow[(ens,demand),2030,2,3:3] scenario_tail_excess[2] -1.5
    flow[(ens,demand),2030,2,3:3] consumer_balance[demand,2030,2,3:3] 1
    flow[(ens,demand),2030,2,3:3] OBJ 0.30000000000000004
    value_at_risk_threshold_mu scenario_tail_excess[1] 1
    value_at_risk_threshold_mu scenario_tail_excess[2] 1
    value_at_risk_threshold_mu OBJ 0.5
    tail_excess_slack_xi[1] scenario_tail_excess[1] 1
    tail_excess_slack_xi[1] OBJ 1.5000000000000002
    tail_excess_slack_xi[2] scenario_tail_excess[2] 1
    tail_excess_slack_xi[2] OBJ 1.0000000000000002
RHS
    rhs       max_output_flows_limit_aggregated_vintage_method[ens,2030,1,1:1] 0.2
    rhs       max_output_flows_limit_aggregated_vintage_method[ens,2030,1,2:2] 0.2
    rhs       max_output_flows_limit_aggregated_vintage_method[ens,2030,1,3:3] 0.2
    rhs       max_output_flows_limit_aggregated_vintage_method[ens,2030,2,1:1] 0.2
    rhs       max_output_flows_limit_aggregated_vintage_method[ens,2030,2,2:2] 0.2
    rhs       max_output_flows_limit_aggregated_vintage_method[ens,2030,2,3:3] 0.2
    rhs       max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,1:1] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,2:2] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ocgt,2030,1,3:3] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,1:1] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,2:2] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ocgt,2030,2,3:3] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,1,1:1] 0.08000000000000002
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,1,2:2] 0.08000000000000002
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,1,3:3] 0.08000000000000002
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,2,1:1] 0.010000000000000002
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,2,2:2] 0.010000000000000002
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,2,3:3] 0.010000000000000002
    rhs       scenario_tail_excess[1] 0
    rhs       scenario_tail_excess[2] 0
    rhs       consumer_balance[demand,2030,1,1:1] 0.1
    rhs       consumer_balance[demand,2030,1,2:2] 0.1
    rhs       consumer_balance[demand,2030,1,3:3] 0.1
    rhs       consumer_balance[demand,2030,2,1:1] 0.1
    rhs       consumer_balance[demand,2030,2,2:2] 0.1
    rhs       consumer_balance[demand,2030,2,3:3] 0.1
RANGES
BOUNDS
 LO bounds    flow[(wind,demand),2030,1,1:1] 0
 PL bounds    flow[(wind,demand),2030,1,1:1]
 LO bounds    flow[(wind,demand),2030,1,2:2] 0
 PL bounds    flow[(wind,demand),2030,1,2:2]
 LO bounds    flow[(wind,demand),2030,1,3:3] 0
 PL bounds    flow[(wind,demand),2030,1,3:3]
 LO bounds    flow[(ocgt,demand),2030,1,1:1] 0
 PL bounds    flow[(ocgt,demand),2030,1,1:1]
 LO bounds    flow[(ocgt,demand),2030,1,2:2] 0
 PL bounds    flow[(ocgt,demand),2030,1,2:2]
 LO bounds    flow[(ocgt,demand),2030,1,3:3] 0
 PL bounds    flow[(ocgt,demand),2030,1,3:3]
 LO bounds    flow[(ens,demand),2030,1,1:1] 0
 PL bounds    flow[(ens,demand),2030,1,1:1]
 LO bounds    flow[(ens,demand),2030,1,2:2] 0
 PL bounds    flow[(ens,demand),2030,1,2:2]
 LO bounds    flow[(ens,demand),2030,1,3:3] 0
 PL bounds    flow[(ens,demand),2030,1,3:3]
 LO bounds    flow[(wind,demand),2030,2,1:1] 0
 PL bounds    flow[(wind,demand),2030,2,1:1]
 LO bounds    flow[(wind,demand),2030,2,2:2] 0
 PL bounds    flow[(wind,demand),2030,2,2:2]
 LO bounds    flow[(wind,demand),2030,2,3:3] 0
 PL bounds    flow[(wind,demand),2030,2,3:3]
 LO bounds    flow[(ocgt,demand),2030,2,1:1] 0
 PL bounds    flow[(ocgt,demand),2030,2,1:1]
 LO bounds    flow[(ocgt,demand),2030,2,2:2] 0
 PL bounds    flow[(ocgt,demand),2030,2,2:2]
 LO bounds    flow[(ocgt,demand),2030,2,3:3] 0
 PL bounds    flow[(ocgt,demand),2030,2,3:3]
 LO bounds    flow[(ens,demand),2030,2,1:1] 0
 PL bounds    flow[(ens,demand),2030,2,1:1]
 LO bounds    flow[(ens,demand),2030,2,2:2] 0
 PL bounds    flow[(ens,demand),2030,2,2:2]
 LO bounds    flow[(ens,demand),2030,2,3:3] 0
 PL bounds    flow[(ens,demand),2030,2,3:3]
 LO bounds    value_at_risk_threshold_mu 0
 PL bounds    value_at_risk_threshold_mu
 LO bounds    tail_excess_slack_xi[1] 0
 PL bounds    tail_excess_slack_xi[1]
 LO bounds    tail_excess_slack_xi[2] 0
 PL bounds    tail_excess_slack_xi[2]
ENDATA
