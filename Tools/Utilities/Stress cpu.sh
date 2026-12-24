#!/bin/bash
# Stress cpu.sh

##################################################################
#                                                                #
#                       CPU Stress Utility                       #
#             Developed by Sergio Melas 2026                     #
#                                                                #
#                  Email: sergiomelas@gmail.com                  #
#                      Released under GPL V2.0                   #
#                                                                #
##################################################################

stress --cpu $(nproc) --timeout 60s
