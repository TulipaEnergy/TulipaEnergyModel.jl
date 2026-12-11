NAME
ROWS
 N  OBJ
 L  max_output_flows_limit_aggregated_vintage_method[H2,2030,1,1:6]
 L  max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,1:1]
 L  max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,2:2]
 L  max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,3:3]
 L  max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,4:4]
 L  max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,5:5]
 L  max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,6:6]
 L  max_output_flows_limit_aggregated_vintage_method[phs,2030,1,1:4]
 L  max_output_flows_limit_aggregated_vintage_method[phs,2030,1,5:6]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,1,1:2]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,1,3:3]
 L  max_output_flows_limit_aggregated_vintage_method[wind,2030,1,4:6]
 L  max_input_flows_limit_aggregated_vintage_method[phs,2030,1,1:3]
 L  max_input_flows_limit_aggregated_vintage_method[phs,2030,1,4:6]
 L  max_storage_level_intra_rep_period_limit[phs,2030,1,1:6]
 L  max_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,1:3]
 L  max_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,4:6]
 G  min_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,1:3]
 G  min_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,4:6]
 E  consumer_balance[balance,2030,1,1:1]
 E  consumer_balance[balance,2030,1,2:2]
 E  consumer_balance[balance,2030,1,3:3]
 E  consumer_balance[balance,2030,1,4:4]
 E  consumer_balance[balance,2030,1,5:5]
 E  consumer_balance[balance,2030,1,6:6]
 E  consumer_balance[demand,2030,1,1:3]
 E  consumer_balance[demand,2030,1,4:6]
 E  balance_storage_rep_period[phs,2030,1,1:6]
 E  conversion_balance[ccgt,2030,1,1:6]
COLUMNS
    flow[(phs,balance),2030,1,1:4] max_output_flows_limit_aggregated_vintage_method[phs,2030,1,1:4] 1
    flow[(phs,balance),2030,1,1:4] consumer_balance[balance,2030,1,1:1] 1
    flow[(phs,balance),2030,1,1:4] consumer_balance[balance,2030,1,2:2] 1
    flow[(phs,balance),2030,1,1:4] consumer_balance[balance,2030,1,3:3] 1
    flow[(phs,balance),2030,1,1:4] consumer_balance[balance,2030,1,4:4] 1
    flow[(phs,balance),2030,1,1:4] balance_storage_rep_period[phs,2030,1,1:6] 4.444444444444445
    flow[(phs,balance),2030,1,1:4] OBJ 4.0e-6
    flow[(phs,balance),2030,1,5:6] max_output_flows_limit_aggregated_vintage_method[phs,2030,1,5:6] 1
    flow[(phs,balance),2030,1,5:6] consumer_balance[balance,2030,1,5:5] 1
    flow[(phs,balance),2030,1,5:6] consumer_balance[balance,2030,1,6:6] 1
    flow[(phs,balance),2030,1,5:6] balance_storage_rep_period[phs,2030,1,1:6] 2.2222222222222223
    flow[(phs,balance),2030,1,5:6] OBJ 2.0e-6
    flow[(H2,ccgt),2030,1,1:6] max_output_flows_limit_aggregated_vintage_method[H2,2030,1,1:6] 1
    flow[(H2,ccgt),2030,1,1:6] conversion_balance[ccgt,2030,1,1:6] 3
    flow[(H2,ccgt),2030,1,1:6] OBJ 6.000000000000001e-5
    flow[(ccgt,balance),2030,1,1:1] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,1:1] 1
    flow[(ccgt,balance),2030,1,1:1] consumer_balance[balance,2030,1,1:1] 1
    flow[(ccgt,balance),2030,1,1:1] conversion_balance[ccgt,2030,1,1:6] -1
    flow[(ccgt,balance),2030,1,1:1] OBJ 5.0e-5
    flow[(ccgt,balance),2030,1,2:2] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,2:2] 1
    flow[(ccgt,balance),2030,1,2:2] consumer_balance[balance,2030,1,2:2] 1
    flow[(ccgt,balance),2030,1,2:2] conversion_balance[ccgt,2030,1,1:6] -1
    flow[(ccgt,balance),2030,1,2:2] OBJ 5.0e-5
    flow[(ccgt,balance),2030,1,3:3] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,3:3] 1
    flow[(ccgt,balance),2030,1,3:3] consumer_balance[balance,2030,1,3:3] 1
    flow[(ccgt,balance),2030,1,3:3] conversion_balance[ccgt,2030,1,1:6] -1
    flow[(ccgt,balance),2030,1,3:3] OBJ 5.0e-5
    flow[(ccgt,balance),2030,1,4:4] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,4:4] 1
    flow[(ccgt,balance),2030,1,4:4] consumer_balance[balance,2030,1,4:4] 1
    flow[(ccgt,balance),2030,1,4:4] conversion_balance[ccgt,2030,1,1:6] -1
    flow[(ccgt,balance),2030,1,4:4] OBJ 5.0e-5
    flow[(ccgt,balance),2030,1,5:5] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,5:5] 1
    flow[(ccgt,balance),2030,1,5:5] consumer_balance[balance,2030,1,5:5] 1
    flow[(ccgt,balance),2030,1,5:5] conversion_balance[ccgt,2030,1,1:6] -1
    flow[(ccgt,balance),2030,1,5:5] OBJ 5.0e-5
    flow[(ccgt,balance),2030,1,6:6] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,6:6] 1
    flow[(ccgt,balance),2030,1,6:6] consumer_balance[balance,2030,1,6:6] 1
    flow[(ccgt,balance),2030,1,6:6] conversion_balance[ccgt,2030,1,1:6] -1
    flow[(ccgt,balance),2030,1,6:6] OBJ 5.0e-5
    flow[(wind,balance),2030,1,1:2] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,1:2] 1
    flow[(wind,balance),2030,1,1:2] consumer_balance[balance,2030,1,1:1] 1
    flow[(wind,balance),2030,1,1:2] consumer_balance[balance,2030,1,2:2] 1
    flow[(wind,balance),2030,1,1:2] OBJ 1.0e-5
    flow[(wind,balance),2030,1,3:6] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,3:3] 1
    flow[(wind,balance),2030,1,3:6] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,4:6] 1
    flow[(wind,balance),2030,1,3:6] consumer_balance[balance,2030,1,3:3] 1
    flow[(wind,balance),2030,1,3:6] consumer_balance[balance,2030,1,4:4] 1
    flow[(wind,balance),2030,1,3:6] consumer_balance[balance,2030,1,5:5] 1
    flow[(wind,balance),2030,1,3:6] consumer_balance[balance,2030,1,6:6] 1
    flow[(wind,balance),2030,1,3:6] OBJ 2.0e-5
    flow[(balance,demand),2030,1,1:3] max_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,1:3] 1
    flow[(balance,demand),2030,1,1:3] min_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,1:3] 1
    flow[(balance,demand),2030,1,1:3] consumer_balance[balance,2030,1,1:1] -1
    flow[(balance,demand),2030,1,1:3] consumer_balance[balance,2030,1,2:2] -1
    flow[(balance,demand),2030,1,1:3] consumer_balance[balance,2030,1,3:3] -1
    flow[(balance,demand),2030,1,1:3] consumer_balance[demand,2030,1,1:3] 1
    flow[(balance,demand),2030,1,1:3] OBJ 3.0e-7
    flow[(balance,demand),2030,1,4:6] max_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,4:6] 1
    flow[(balance,demand),2030,1,4:6] min_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,4:6] 1
    flow[(balance,demand),2030,1,4:6] consumer_balance[balance,2030,1,4:4] -1
    flow[(balance,demand),2030,1,4:6] consumer_balance[balance,2030,1,5:5] -1
    flow[(balance,demand),2030,1,4:6] consumer_balance[balance,2030,1,6:6] -1
    flow[(balance,demand),2030,1,4:6] consumer_balance[demand,2030,1,4:6] 1
    flow[(balance,demand),2030,1,4:6] OBJ 3.0e-7
    flow[(wind,phs),2030,1,1:3] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,1:2] 1
    flow[(wind,phs),2030,1,1:3] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,3:3] 1
    flow[(wind,phs),2030,1,1:3] max_input_flows_limit_aggregated_vintage_method[phs,2030,1,1:3] 1
    flow[(wind,phs),2030,1,1:3] balance_storage_rep_period[phs,2030,1,1:6] -2.7
    flow[(wind,phs),2030,1,1:3] OBJ 6.0e-6
    flow[(wind,phs),2030,1,4:6] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,4:6] 1
    flow[(wind,phs),2030,1,4:6] max_input_flows_limit_aggregated_vintage_method[phs,2030,1,4:6] 1
    flow[(wind,phs),2030,1,4:6] balance_storage_rep_period[phs,2030,1,1:6] -2.7
    flow[(wind,phs),2030,1,4:6] OBJ 6.0e-6
    assets_decommission[H2,2030,2030] max_output_flows_limit_aggregated_vintage_method[H2,2030,1,1:6] 0.4
    assets_decommission[ccgt,2030,2030] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,1:1] 0.1
    assets_decommission[ccgt,2030,2030] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,2:2] 0.1
    assets_decommission[ccgt,2030,2030] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,3:3] 0.1
    assets_decommission[ccgt,2030,2030] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,4:4] 0.1
    assets_decommission[ccgt,2030,2030] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,5:5] 0.1
    assets_decommission[ccgt,2030,2030] max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,6:6] 0.1
    assets_decommission[wind,2030,2030] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,1:2] 0.0055000000000000005
    assets_decommission[wind,2030,2030] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,3:3] 0.0055000000000000005
    assets_decommission[wind,2030,2030] max_output_flows_limit_aggregated_vintage_method[wind,2030,1,4:6] 0.0051666666666666675
    assets_decommission[phs,2030,2030] max_output_flows_limit_aggregated_vintage_method[phs,2030,1,1:4] 0.025
    assets_decommission[phs,2030,2030] max_output_flows_limit_aggregated_vintage_method[phs,2030,1,5:6] 0.025
    assets_decommission[phs,2030,2030] max_input_flows_limit_aggregated_vintage_method[phs,2030,1,1:3] 0.025
    assets_decommission[phs,2030,2030] max_input_flows_limit_aggregated_vintage_method[phs,2030,1,4:6] 0.025
    flows_decommission[("balance",_"demand"),2030,2030] max_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,1:3] 0.2
    flows_decommission[("balance",_"demand"),2030,2030] max_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,4:6] 0.2
    flows_decommission[("balance",_"demand"),2030,2030] min_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,1:3] -0.2
    flows_decommission[("balance",_"demand"),2030,2030] min_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,4:6] -0.2
    storage_level_intra_rep_period[phs,2030,1,1:6] max_storage_level_intra_rep_period_limit[phs,2030,1,1:6] 1
    storage_level_intra_rep_period[phs,2030,1,1:6] balance_storage_rep_period[phs,2030,1,1:6] 1
RHS
    rhs       max_output_flows_limit_aggregated_vintage_method[H2,2030,1,1:6] 0.4
    rhs       max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,1:1] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,2:2] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,3:3] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,4:4] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,5:5] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[ccgt,2030,1,6:6] 0.1
    rhs       max_output_flows_limit_aggregated_vintage_method[phs,2030,1,1:4] 0.025
    rhs       max_output_flows_limit_aggregated_vintage_method[phs,2030,1,5:6] 0.025
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,1,1:2] 0.011000000000000001
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,1,3:3] 0.011000000000000001
    rhs       max_output_flows_limit_aggregated_vintage_method[wind,2030,1,4:6] 0.010333333333333335
    rhs       max_input_flows_limit_aggregated_vintage_method[phs,2030,1,1:3] 0.025
    rhs       max_input_flows_limit_aggregated_vintage_method[phs,2030,1,4:6] 0.025
    rhs       max_storage_level_intra_rep_period_limit[phs,2030,1,1:6] 0.15
    rhs       max_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,1:3] 0.2
    rhs       max_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,4:6] 0.2
    rhs       min_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,1:3] -0.2
    rhs       min_transport_flow_limit_aggregated_vintage_method[(balance,demand),2030,1,4:6] -0.2
    rhs       consumer_balance[balance,2030,1,1:1] 0
    rhs       consumer_balance[balance,2030,1,2:2] 0
    rhs       consumer_balance[balance,2030,1,3:3] 0
    rhs       consumer_balance[balance,2030,1,4:4] 0
    rhs       consumer_balance[balance,2030,1,5:5] 0
    rhs       consumer_balance[balance,2030,1,6:6] 0
    rhs       consumer_balance[demand,2030,1,1:3] 0.085
    rhs       consumer_balance[demand,2030,1,4:6] 0.06999999999999999
    rhs       balance_storage_rep_period[phs,2030,1,1:6] 0
    rhs       conversion_balance[ccgt,2030,1,1:6] 0
RANGES
BOUNDS
 LO bounds    flow[(phs,balance),2030,1,1:4] 0
 PL bounds    flow[(phs,balance),2030,1,1:4]
 LO bounds    flow[(phs,balance),2030,1,5:6] 0
 PL bounds    flow[(phs,balance),2030,1,5:6]
 LO bounds    flow[(H2,ccgt),2030,1,1:6] 0
 PL bounds    flow[(H2,ccgt),2030,1,1:6]
 LO bounds    flow[(ccgt,balance),2030,1,1:1] 0
 PL bounds    flow[(ccgt,balance),2030,1,1:1]
 LO bounds    flow[(ccgt,balance),2030,1,2:2] 0
 PL bounds    flow[(ccgt,balance),2030,1,2:2]
 LO bounds    flow[(ccgt,balance),2030,1,3:3] 0
 PL bounds    flow[(ccgt,balance),2030,1,3:3]
 LO bounds    flow[(ccgt,balance),2030,1,4:4] 0
 PL bounds    flow[(ccgt,balance),2030,1,4:4]
 LO bounds    flow[(ccgt,balance),2030,1,5:5] 0
 PL bounds    flow[(ccgt,balance),2030,1,5:5]
 LO bounds    flow[(ccgt,balance),2030,1,6:6] 0
 PL bounds    flow[(ccgt,balance),2030,1,6:6]
 LO bounds    flow[(wind,balance),2030,1,1:2] 0
 PL bounds    flow[(wind,balance),2030,1,1:2]
 LO bounds    flow[(wind,balance),2030,1,3:6] 0
 PL bounds    flow[(wind,balance),2030,1,3:6]
 FR bounds    flow[(balance,demand),2030,1,1:3]
 FR bounds    flow[(balance,demand),2030,1,4:6]
 LO bounds    flow[(wind,phs),2030,1,1:3] 0
 PL bounds    flow[(wind,phs),2030,1,1:3]
 LO bounds    flow[(wind,phs),2030,1,4:6] 0
 PL bounds    flow[(wind,phs),2030,1,4:6]
 LO bounds    assets_decommission[H2,2030,2030] 0
 PL bounds    assets_decommission[H2,2030,2030]
 LO bounds    assets_decommission[ccgt,2030,2030] 0
 PL bounds    assets_decommission[ccgt,2030,2030]
 LO bounds    assets_decommission[wind,2030,2030] 0
 PL bounds    assets_decommission[wind,2030,2030]
 LO bounds    assets_decommission[phs,2030,2030] 0
 PL bounds    assets_decommission[phs,2030,2030]
 LO bounds    flows_decommission[("balance",_"demand"),2030,2030] 0
 PL bounds    flows_decommission[("balance",_"demand"),2030,2030]
 LO bounds    storage_level_intra_rep_period[phs,2030,1,1:6] 0
 PL bounds    storage_level_intra_rep_period[phs,2030,1,1:6]
ENDATA
